package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

// recoverMiddleware guarantees a bad request or handler bug never crashes KStreaming.
func recoverMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		defer func() {
			if err := recover(); err != nil {
				log.Printf("[HTTP PANIC] %s %s: %v", r.Method, r.URL.Path, err)
				http.Error(w, "internal server error", http.StatusInternalServerError)
			}
		}()
		next.ServeHTTP(w, r)
	})
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	hub := NewChatHub()
	go hub.Run(ctx)

	mux := http.NewServeMux()

	// POST /v1/chat/send - Submit a new live chat comment
	mux.HandleFunc("POST /v1/chat/send", func(w http.ResponseWriter, r *http.Request) {
		// Cap request body at 4KB to prevent memory exhaustion attacks
		r.Body = http.MaxBytesReader(w, r.Body, 4096)

		var msg ChatMessage
		if err := json.NewDecoder(r.Body).Decode(&msg); err != nil {
			http.Error(w, "invalid payload", http.StatusBadRequest)
			return
		}
		if msg.StreamID == "" || msg.UserID == "" || msg.Username == "" {
			http.Error(w, "missing required fields", http.StatusBadRequest)
			return
		}

		if err := hub.Publish(msg); err != nil {
			http.Error(w, err.Error(), http.StatusTooManyRequests)
			return
		}

		w.WriteHeader(http.StatusAccepted)
	})

	// GET /v1/chat/stream?stream_id=123 - Real-time SSE feed for KStreaming iOS app
	mux.HandleFunc("GET /v1/chat/stream", func(w http.ResponseWriter, r *http.Request) {
		streamID := r.URL.Query().Get("stream_id")
		if streamID == "" {
			http.Error(w, "stream_id is required", http.StatusBadRequest)
			return
		}

		flusher, ok := w.(http.Flusher)
		if !ok {
			http.Error(w, "streaming unsupported", http.StatusInternalServerError)
			return
		}

		w.Header().Set("Content-Type", "text/event-stream")
		w.Header().Set("Cache-Control", "no-cache")
		w.Header().Set("Connection", "keep-alive")

		client := &Client{
			ID:       fmt.Sprintf("viewer-%d", time.Now().UnixNano()),
			StreamID: streamID,
			Send:     make(chan []byte, ClientBufferSize),
		}

		if !hub.Register(client) {
			http.Error(w, "chat room full", http.StatusServiceUnavailable)
			return
		}
		defer hub.Unregister(client)

		heartbeat := time.NewTicker(15 * time.Second)
		defer heartbeat.Stop()

		for {
			select {
			case <-r.Context().Done():
				return
			case <-ctx.Done():
				return
			case data, open := <-client.Send:
				if !open {
					return
				}
				fmt.Fprintf(w, "data: %s\n\n", data)
				flusher.Flush()
			case <-heartbeat.C:
				// Keeps mobile cellular/Wi-Fi connections alive through NATs
				fmt.Fprintf(w, ": ping\n\n")
				flusher.Flush()
			}
		}
	})

	server := &http.Server{
		Addr:              ":8080",
		Handler:           recoverMiddleware(mux),
		ReadHeaderTimeout: 5 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	go func() {
		log.Println("KStreaming Chat Service listening on :8080")
		if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("Server failed: %v", err)
		}
	}()

	<-ctx.Done()
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	_ = server.Shutdown(shutdownCtx)
}
