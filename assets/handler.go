package main

import (
	"context"
	"encoding/json"
	"fmt"
	"html"
	"log"
	"net/http"
	"strings"
	"sync"
	"time"
	"unicode/utf8"
)

const (
	MaxCommentLength    = 300
	ClientBufferSize    = 64                // Drops messages for slow clients instead of blocking the server
	BroadcastBufferSize = 2048              // Absorbs sudden chat spikes
	RateLimitWindow     = 2 * time.Second   // Minimum time between messages per user
	MaxClientsPerRoom   = 50000             // Hard cap to prevent OOM
)

// ChatMessage represents a sanitized live chat comment.
type ChatMessage struct {
	ID            string `json:"id"`
	StreamID      string `json:"stream_id"`
	UserID        string `json:"user_id"`
	Username      string `json:"username"`
	BadgeMonths   int    `json:"badge_months,omitempty"`
	Content       string `json:"content"`
	TimestampUnix int64  `json:"timestamp"`
}

// Client represents a connected viewer watching a stream's chat.
type Client struct {
	ID       string
	StreamID string
	Send     chan []byte
}

// ChatHub manages all active stream rooms and broadcasts safely.
type ChatHub struct {
	mu          sync.RWMutex
	rooms       map[string]map[*Client]struct{}
	rateLimiter map[string]time.Time
	broadcast   chan ChatMessage
}

func NewChatHub() *ChatHub {
	return &ChatHub{
		rooms:       make(map[string]map[*Client]struct{}),
		rateLimiter: make(map[string]time.Time),
		broadcast:   make(chan ChatMessage, BroadcastBufferSize),
	}
}

// Run processes incoming messages in a single-writer loop with panic recovery.
func (h *ChatHub) Run(ctx context.Context) {
	cleanupTicker := time.NewTicker(1 * time.Minute)
	defer cleanupTicker.Stop()

	for {
		select {
		case <-ctx.Done():
			return

		case msg := <-h.broadcast:
			h.safeBroadcast(msg)

		case <-cleanupTicker.C:
			h.cleanupRateLimiter()
		}
	}
}

func (h *ChatHub) safeBroadcast(msg ChatMessage) {
	defer func() {
		if r := recover(); r != nil {
			log.Printf("[ChatHub] Recovered from broadcast panic: %v", r)
		}
	}()

	payload, err := json.Marshal(msg)
	if err != nil {
		log.Printf("[ChatHub] Failed to marshal comment: %v", err)
		return
	}

	h.mu.RLock()
	clients := h.rooms[msg.StreamID]
	for client := range clients {
		// Non-blocking send: if a viewer has a slow connection and their buffer
		// is full, skip sending to them rather than stalling the entire stream.
		select {
		case client.Send <- payload:
		default:
			// Backpressure shed: drop packet for lagging client
		}
	}
	h.mu.RUnlock()
}

func (h *ChatHub) Register(c *Client) bool {
	h.mu.Lock()
	defer h.mu.Unlock()

	if h.rooms[c.StreamID] == nil {
		h.rooms[c.StreamID] = make(map[*Client]struct{})
	}
	if len(h.rooms[c.StreamID]) >= MaxClientsPerRoom {
		return false
	}

	h.rooms[c.StreamID][c] = struct{}{}
	return true
}

func (h *ChatHub) Unregister(c *Client) {
	h.mu.Lock()
	defer h.mu.Unlock()

	if clients, ok := h.rooms[c.StreamID]; ok {
		if _, exists := clients[c]; exists {
			delete(clients, c)
			close(c.Send)
		}
		if len(clients) == 0 {
			delete(h.rooms, c.StreamID)
		}
	}
}

// Publish validates, rate-limits, and enqueues a comment without blocking.
func (h *ChatHub) Publish(msg ChatMessage) error {
	content := strings.TrimSpace(msg.Content)
	if content == "" {
		return fmt.Errorf("comment cannot be empty")
	}
	if utf8.RuneCountInString(content) > MaxCommentLength {
		return fmt.Errorf("comment exceeds %d characters", MaxCommentLength)
	}

	// Enforce per-user rate limit
	h.mu.Lock()
	lastSent, exists := h.rateLimiter[msg.UserID]
	now := time.Now()
	if exists && now.Sub(lastSent) < RateLimitWindow {
		h.mu.Unlock()
		return fmt.Errorf("sending comments too fast")
	}
	h.rateLimiter[msg.UserID] = now
	h.mu.Unlock()

	msg.Content = html.EscapeString(content)
	msg.TimestampUnix = now.Unix()
	if msg.ID == "" {
		msg.ID = fmt.Sprintf("%s-%d", msg.UserID, now.UnixNano())
	}

	// Non-blocking enqueue to absorb extreme traffic spikes safely
	select {
	case h.broadcast <- msg:
		return nil
	default:
		return fmt.Errorf("chat server busy, try again")
	}
}

func (h *ChatHub) cleanupRateLimiter() {
	h.mu.Lock()
	defer h.mu.Unlock()

	cutoff := time.Now().Add(-5 * time.Minute)
	for userID, lastSeen := range h.rateLimiter {
		if lastSeen.Before(cutoff) {
			delete(h.rateLimiter, userID)
		}
	}
}
