package com.tange.sdk.demo.scenes

/** Small host policy separated from Android so callback races can be exercised without ads. */
internal class SceneRequestGate {
    private var generation = 0
    private var terminal = true
    var shown = false
        private set
    fun begin(): Int { generation++; terminal = false; shown = false; return generation }
    fun active(token: Int) = token == generation && !terminal
    fun markShown(token: Int): Boolean {
        if (!active(token) || shown) return false
        shown = true; return true
    }
    fun finish(token: Int): Boolean {
        if (!active(token)) return false
        terminal = true; return true
    }
    fun cancel() { generation++; terminal = true }
}

internal object SceneIntervals {
    fun remaining(now: Long, last: Long, interval: Long): Long =
        if (last <= 0 || interval <= 0) 0 else (interval - (now - last).coerceAtLeast(0)).coerceAtLeast(0)
}

/** Mirrors the original event-access fallback; duration credits require a real reward. */
internal class RewardAccessSession {
    private val unlocked = mutableSetOf<String>()
    var seconds = 0
        private set
    fun addDuration() { seconds += 60 }
    fun consumeSecond(): Boolean { if (seconds <= 0) return false; seconds--; return true }
    fun isUnlocked(key: String) = key in unlocked
    fun completeEvent(key: String, rewarded: Boolean, error: String?, allowFailureFallback: Boolean): Boolean {
        if (rewarded || (allowFailureFallback && error != null)) unlocked += key
        return isUnlocked(key)
    }
}
