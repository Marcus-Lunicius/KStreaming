#pragma once

#include <chrono>
#include <cstdint>
#include <mutex>
#include <string>

namespace kstreaming {

class StreamTimer {
public:
    using Clock = std::chrono::steady_clock;
    using Duration = std::chrono::milliseconds;

    explicit StreamTimer(uint64_t initialLifetimeMs = 0);

    // Stream lifecycle controls
    void start();
    void pause();
    void resume();
    void stop();
    void resetSession();

    // State queries
    bool isRunning() const;
    bool isPaused() const;

    // Elapsed time queries (milliseconds & seconds)
    uint64_t sessionElapsedMs() const;
    uint64_t lifetimeTotalMs() const;
    double sessionElapsedSeconds() const;
    double lifetimeTotalSeconds() const;

    // Formatted strings ("HH:MM:SS")
    std::string formattedSessionTime() const;
    std::string formattedLifetimeTime() const;
    static std::string formatDurationMs(uint64_t totalMs);

private:
    mutable std::mutex mutex_;
    Clock::time_point startTime_;
    Duration accumulatedSession_{0};
    Duration storedLifetime_{0};
    bool running_{false};
    bool paused_{false};

    uint64_t currentSessionMsLocked() const;
};

} // namespace kstreaming

// C ABI Bridge for direct Swift interoperability
#ifdef __cplusplus
extern "C" {
#endif

typedef struct KStreamTimerRef* KStreamTimerHandle;

KStreamTimerHandle ks_timer_create(uint64_t initial_lifetime_ms);
void ks_timer_destroy(KStreamTimerHandle timer);

void ks_timer_start(KStreamTimerHandle timer);
void ks_timer_pause(KStreamTimerHandle timer);
void ks_timer_resume(KStreamTimerHandle timer);
void ks_timer_stop(KStreamTimerHandle timer);

uint64_t ks_timer_session_ms(KStreamTimerHandle timer);
uint64_t ks_timer_lifetime_ms(KStreamTimerHandle timer);
void ks_timer_format_session(KStreamTimerHandle timer, char* buffer, size_t buffer_size);
void ks_timer_format_lifetime(KStreamTimerHandle timer, char* buffer, size_t buffer_size);

#ifdef __cplusplus
}
#endif
