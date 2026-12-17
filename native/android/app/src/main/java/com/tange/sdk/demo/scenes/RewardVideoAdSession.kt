package com.tange.sdk.demo.scenes

/** SDK-independent state machine; all entry points/callbacks run on Scheduler.execute. */
internal class RewardVideoAdSession<H : Any>(
    private val scheduler: Scheduler,
    private val createAdvert: (H, Events) -> Advert<H>?,
    private val isHostValid: (H) -> Boolean,
    private val isEnabled: () -> Boolean,
    private val timeoutMs: () -> Long,
    private val errorText: (Error) -> String,
    private val log: (String) -> Unit = {},
) {
    interface Scheduler {
        fun execute(action: () -> Unit)
        fun schedule(delayMs: Long, action: () -> Unit): () -> Unit
    }
    interface Advert<H> {
        // A native SDK controller owns its own load and presentation deadlines.
        val managesDeadlines: Boolean get() = false
        fun isReady(): Boolean
        fun load(host: H, timeoutMs: Long)
        fun show(host: H)
        fun close()
    }
    interface Events {
        fun canShow(): Boolean
        fun onLoaded()
        fun onShown()
        fun onReward()
        fun onClosed()
        fun onFailed(message: String?)
    }
    enum class Error { DISABLED, UNAVAILABLE, BUSY, INVALID_HOST, TIMEOUT, FAILED }

    private var advert: Advert<H>? = null
    private var generation = 0L
    private var requestSequence = 0L
    private var timeoutSequence = 0L
    private var cancelTimeout: (() -> Unit)? = null
    private var pendingHost: H? = null
    private var callback: ((Boolean, String?) -> Unit)? = null
    private var rewardAction: (() -> Unit)? = null
    private var showPreparation: ((() -> Unit) -> Unit)? = null
    private var preparingShow = false
    private var pendingShow = false
    private var rewardGranted = false
    private var showStarted = false
    private var closing = false
    @Volatile var isLoading = false
        private set
    @Volatile var isShowing = false
        private set

    fun isReady(): Boolean = advert?.isReady() == true && !isShowing
    fun preLoad(host: H) = scheduler.execute { preLoadNow(host) }

    private fun preLoadNow(host: H) {
        if (!isHostValid(host) || !isEnabled()) return
        // onResume can precede the SDK close callback. Do not load/rebind its listener here.
        if (isShowing || closing) {
            log("preLoad deferred until ad close")
            return
        }
        load(host)
    }

    fun show(
        host: H,
        onReward: () -> Unit,
        prepareShow: ((() -> Unit) -> Unit)? = null,
        result: (Boolean, String?) -> Unit,
    ) = scheduler.execute {
        if (!isHostValid(host)) {
            result(false, errorText(Error.INVALID_HOST))
            return@execute
        }
        if (!isEnabled()) {
            result(false, errorText(Error.DISABLED))
            return@execute
        }
        // Never replace the callback/event belonging to an existing request.
        if (callback != null || isShowing || closing) {
            result(false, errorText(Error.BUSY))
            return@execute
        }
        pendingHost = host
        ++requestSequence
        callback = result
        rewardAction = onReward
        showPreparation = prepareShow
        rewardGranted = false
        pendingShow = true
        try {
            val current = getAdvert(host) ?: return@execute fail(errorText(Error.UNAVAILABLE))
            if (current.isReady()) showLoaded(host) else load(host)
        } catch (e: Exception) {
            fail(e.message)
        }
    }

    /** Detach only this page's request, never another page's request or a usable cache. */
    fun cancel(host: H) = scheduler.execute {
        if (pendingHost !== host) return@execute
        log("cancel request generation=$generation isShowing=$isShowing rewarded=$rewardGranted")
        val wasPreparing = preparingShow
        clearRequest()
        if (!isShowing || wasPreparing) {
            disposeAdvert()
            isShowing = false
        }
        // A visible ad finishes naturally; its reward/close cannot target the detached page.
    }

    fun close() = scheduler.execute {
        val result = callback
        clearRequest()
        disposeAdvert()
        isShowing = false
        closing = false
        showStarted = false
        result?.invoke(false, null)
    }

    private fun load(host: H) {
        if (isShowing || closing) return
        try {
            val current = getAdvert(host) ?: return fail(errorText(Error.UNAVAILABLE))
            if (current.isReady()) {
                isLoading = false
                stopTimeout()
                if (pendingShow) pendingHost?.let { showLoaded(it) }
                return
            }
            if (isLoading) {
                log("reuse in-flight load generation=$generation")
                return // Original timeout remains active even when the SDK says 'already loading'.
            }
            isLoading = true
            val timeout = timeoutMs().coerceAtLeast(1L)
            if (!current.managesDeadlines) startTimeout(timeout)
            log("load generation=$generation timeout=$timeout")
            current.load(host, timeout)
        } catch (e: Exception) {
            fail(e.message)
        }
    }

    private fun showLoaded(host: H) {
        if (!pendingShow || isShowing || closing) return
        if (!isHostValid(host)) return fail(errorText(Error.INVALID_HOST))
        val current = advert ?: return fail(errorText(Error.UNAVAILABLE))
        // Consume BEFORE entering an SDK which may call back synchronously.
        pendingShow = false
        isLoading = false
        isShowing = true
        showStarted = false
        startTimeout(timeoutMs().coerceAtLeast(1L))
        // Reserve the request only after the ad is ready. A page may need to finish an
        // orientation change before entering the SDK; the show-start watchdog covers it.
        preparingShow = true
        val token = generation
        val request = requestSequence
        val prepare = showPreparation
        showPreparation = null
        val proceed: () -> Unit = {
            scheduler.execute {
                if (token == generation && request == requestSequence && preparingShow &&
                    pendingHost === host && callback != null) {
                    preparingShow = false // Consume before SDK calls/reentrant callbacks.
                    try {
                        if (!isHostValid(host)) fail(errorText(Error.INVALID_HOST))
                        else if (!isEnabled()) fail(errorText(Error.DISABLED))
                        else if (!current.isReady()) fail(errorText(Error.UNAVAILABLE))
                        else {
                            // Rotation has its own bounded wait; do not leave the SDK only
                            // the few milliseconds remaining from that preparation window.
                            if (current.managesDeadlines) stopTimeout()
                            else startTimeout(timeoutMs().coerceAtLeast(1L))
                            current.show(host)
                        }
                    } catch (e: Exception) {
                        fail(e.message)
                    }
                }
            }
        }
        try {
            if (prepare != null) prepare(proceed) else proceed()
        } catch (e: Exception) {
            fail(e.message)
        }
    }

    private fun getAdvert(host: H): Advert<H>? {
        advert?.let { return it }
        val token = ++generation
        return createAdvert(host, object : Events {
            private fun deliver(action: () -> Unit) = scheduler.execute {
                if (token == generation) action() else log("ignore stale callback generation=$token")
            }
            override fun canShow(): Boolean = token == generation && isShowing && !preparingShow && !closing &&
                pendingHost?.let(isHostValid) == true

            override fun onLoaded() = deliver {
                log("loaded generation=$token pendingShow=$pendingShow isShowing=$isShowing")
                isLoading = false
                // Auto-caching must not cancel the separate show-start watchdog.
                if (!isShowing) stopTimeout()
                if (pendingShow && !isShowing && !closing) pendingHost?.let { showLoaded(it) }
            }
            override fun onShown() = deliver {
                if (!isShowing || preparingShow || closing) return@deliver
                showStarted = true
                pendingShow = false
                stopTimeout() // Loading timeouts must never interrupt an actually displayed ad.
            }
            override fun onReward() = deliver {
                if (!isShowing || preparingShow || closing || callback == null || rewardGranted) {
                    log("ignore reward generation=$token isShowing=$isShowing closing=$closing"
                        + " hasCallback=${callback != null} rewarded=$rewardGranted")
                    return@deliver
                }
                rewardGranted = true
                rewardAction?.invoke()
            }
            override fun onClosed() = deliver {
                if (!isShowing || preparingShow || closing) return@deliver
                stopTimeout()
                closing = true
                val host = pendingHost
                val result = callback
                val rewarded = rewardGranted
                log("closed generation=$token rewarded=$rewarded")
                clearRequest()
                try {
                    result?.invoke(rewarded, null)
                } finally {
                    if (token == generation) {
                        isShowing = false
                        showStarted = false
                        closing = false
                        // Leave the SDK close callback before requesting the next ad.
                        scheduler.schedule(0) {
                            if (token == generation && host != null) preLoadNow(host)
                        }
                    }
                }
            }
            override fun onFailed(message: String?) = deliver { fail(message) }
        }).also { advert = it }
    }

    private fun startTimeout(delayMs: Long) {
        stopTimeout()
        val token = generation
        val sequence = timeoutSequence
        cancelTimeout = scheduler.schedule(delayMs) {
            if (token == generation && sequence == timeoutSequence &&
                (isLoading || (isShowing && !showStarted))) {
                log("timeout generation=$token isLoading=$isLoading isShowing=$isShowing")
                fail(errorText(Error.TIMEOUT))
            }
        }
    }

    private fun stopTimeout() {
        ++timeoutSequence
        cancelTimeout?.invoke()
        cancelTimeout = null
    }

    private fun fail(message: String?) {
        val result = callback
        clearRequest()
        // Invalidate first: the SDK can send late callbacks even after close().
        disposeAdvert()
        isShowing = false
        showStarted = false
        closing = false
        result?.invoke(false, message?.takeIf { it.isNotBlank() } ?: errorText(Error.FAILED))
    }

    private fun clearRequest() {
        callback = null
        rewardAction = null
        showPreparation = null
        preparingShow = false
        pendingHost = null
        pendingShow = false
        rewardGranted = false
    }

    private fun disposeAdvert() {
        ++generation
        stopTimeout()
        isLoading = false
        val old = advert
        advert = null
        try {
            old?.close()
        } catch (e: Exception) {
            log("close failed: ${e.message}")
        }
    }
}
