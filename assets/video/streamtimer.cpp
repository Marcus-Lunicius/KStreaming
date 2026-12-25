// main c++ code for timer.
#include "streamtimer.hpp"

#include <cstdio>
#include <cstring>

namespace kstreaming {

StreamTimer::StreamTimer(uint64_t initialLifetimeMs)
    : storedLifetime_(Duration(initialLifetimeMs)) {}

void StreamTimer::start() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (running_) return;

    accumulatedSession_ = Duration(0);
    startTime_ = Clock::now();
    running_ = true;
    paused_ = false;
}

void StreamTimer::pause() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!running_ || paused_) return;

    accumulatedSession_ += std::chrono::duration_cast<Duration>(Clock::now() - startTime_);
    paused_ = true;
}

void StreamTimer::resume() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!running_ || !paused_) return;

    startTime_ = Clock::now();
    paused_ = false;
}

void StreamTimer::stop() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!running_) return;

    uint64_t finalSessionMs = currentSessionMsLocked();
    storedLifetime_ += Duration(finalSessionMs);
    accumulatedSession_ = Duration(finalSessionMs);
    running_ = false;
    paused_ = false;
}

void StreamTimer::resetSession() {
    std::lock_guard<std::mutex> lock(mutex_);
    accumulatedSession_ = Duration(0);
    if (running_ && !paused_) {
        startTime_ = Clock::now();
    }
}

bool StreamTimer::isRunning() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return running_;
}

bool StreamTimer::isPaused() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return paused_;
}

uint64_t StreamTimer::currentSessionMsLocked() const {
    if (!running_ || paused_) {
        return static_cast<uint64_t>(accumulatedSession_.count());
    }
    auto liveDelta = std::chrono::duration_cast<Duration>(Clock::now() - startTime_);
    return static_cast<uint64_t>((accumulatedSession_ + liveDelta).count());
}

uint64_t StreamTimer::sessionElapsedMs() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return currentSessionMsLocked();
}

uint64_t StreamTimer::lifetimeTotalMs() const {
    std::lock_guard<std::mutex> lock(mutex_);
    uint64_t base = static_cast<uint64_t>(storedLifetime_.count());
    return running_ ? (base + currentSessionMsLocked()) : base;
}

double StreamTimer::sessionElapsedSeconds() const {
    return static_cast<double>(sessionElapsedMs()) / 1000.0;
}

double StreamTimer::lifetimeTotalSeconds() const {
    return static_cast<double>(lifetimeTotalMs()) / 1000.0;
}

std::string StreamTimer::formatDurationMs(uint64_t totalMs) {
    uint64_t totalSeconds = totalMs / 1000;
    uint64_t hours = totalSeconds / 3600;
    uint64_t minutes = (totalSeconds % 3600) / 60;
    uint64_t seconds = totalSeconds % 60;

    char buf[32];
    std::snprintf(buf, sizeof(buf), "%02llu:%02llu:%02llu",
                  static_cast<unsigned long long>(hours),
                  static_cast<unsigned long long>(minutes),
                  static_cast<unsigned long long>(seconds));
    return std::string(buf);
}

std::string StreamTimer::formattedSessionTime() const {
    return formatDurationMs(sessionElapsedMs());
}

std::string StreamTimer::formattedLifetimeTime() const {
    return formatDurationMs(lifetimeTotalMs());
}

} // namespace kstreaming

// MARK: - C ABI Implementation

extern "C" {

KStreamTimerHandle ks_timer_create(uint64_t initial_lifetime_ms) {
    return reinterpret_cast<KStreamTimerHandle>(
        new kstreaming::StreamTimer(initial_lifetime_ms)
    );
}

void ks_timer_destroy(KStreamTimerHandle timer) {
    delete reinterpret_cast<kstreaming::StreamTimer*>(timer);
}

void ks_timer_start(KStreamTimerHandle timer) {
    if (timer) reinterpret_cast<kstreaming::StreamTimer*>(timer)->start();
}

void ks_timer_pause(KStreamTimerHandle timer) {
    if (timer) reinterpret_cast<kstreaming::StreamTimer*>(timer)->pause();
}

void ks_timer_resume(KStreamTimerHandle timer) {
    if (timer) reinterpret_cast<kstreaming::StreamTimer*>(timer)->resume();
}

void ks_timer_stop(KStreamTimerHandle timer) {
    if (timer) reinterpret_cast<kstreaming::StreamTimer*>(timer)->stop();
}

uint64_t ks_timer_session_ms(KStreamTimerHandle timer) {
    return timer ? reinterpret_cast<kstreaming::StreamTimer*>(timer)->sessionElapsedMs() : 0;
}

uint64_t ks_timer_lifetime_ms(KStreamTimerHandle timer) {
    return timer ? reinterpret_cast<kstreaming::StreamTimer*>(timer)->lifetimeTotalMs() : 0;
}

void ks_timer_format_session(KStreamTimerHandle timer, char* buffer, size_t buffer_size) {
    if (!timer || !buffer || buffer_size == 0) return;
    std::string formatted = reinterpret_cast<kstreaming::StreamTimer*>(timer)->formattedSessionTime();
    std::strncpy(buffer, formatted.c_str(), buffer_size - 1);
    buffer[buffer_size - 1] = '\0';
}

void ks_timer_format_lifetime(KStreamTimerHandle timer, char* buffer, size_t buffer_size) {
    if (!timer || !buffer || buffer_size == 0) return;
    std::string formatted = reinterpret_cast<kstreaming::StreamTimer*>(timer)->formattedLifetimeTime();
    std::strncpy(buffer, formatted.c_str(), buffer_size - 1);
    buffer[buffer_size - 1] = '\0';
}

} // extern "C"
