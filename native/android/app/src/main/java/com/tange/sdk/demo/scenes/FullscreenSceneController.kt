package com.tange.sdk.demo.scenes

/** Prevent hot starts while a host reward action is in progress. */
internal object FullscreenSceneLock {
    private var owner: Any? = null
    val isHeld get() = owner != null
    fun acquire(candidate: Any): Boolean {
        if (owner != null && owner !== candidate) return false
        owner = candidate; return true
    }
    fun release(candidate: Any) { if (owner === candidate) owner = null }
}
