package com.tange.sdk.demo.startup

import android.app.Application
import android.os.Handler
import android.os.Looper
import androidx.lifecycle.LiveData
import androidx.lifecycle.MutableLiveData
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider

sealed class StartupState {
    object Consent : StartupState()
    object Initializing : StartupState()
    data class Prepared(val value: StartupPrepared) : StartupState()
}

/** Retains initialization across rotation without retaining the Activity or starting it twice. */
class DemoStartupViewModel private constructor(
    private val application: Application,
    private val initializeAds: ((StartupPrepared) -> Unit) -> Unit,
    private val timeoutMs: Long,
) : ViewModel() {
    private val handler = Handler(Looper.getMainLooper())
    private val mutableState = MutableLiveData<StartupState>(StartupState.Consent)
    val state: LiveData<StartupState> = mutableState
    private var cleared = false
    private val timeout = Runnable { complete(StartupPrepared(null, "初始化等待超时，已进入首页")) }

    fun start() {
        if (mutableState.value == StartupState.Consent && DemoPrivacy.accepted(application)) initialize()
    }
    fun accept() {
        if (mutableState.value != StartupState.Consent) return
        DemoPrivacy.accept(application)
        initialize()
    }
    fun decline() {
        if (mutableState.value == StartupState.Consent) {
            mutableState.value = StartupState.Prepared(StartupPrepared(null, "本次未同意广告初始化，已跳过启动广告"))
        }
    }
    private fun initialize() {
        mutableState.value = StartupState.Initializing
        handler.postDelayed(timeout, timeoutMs)
        try {
            initializeAds { prepared ->
                if (Looper.myLooper() == Looper.getMainLooper()) complete(prepared)
                else handler.post { complete(prepared) }
            }
        } catch (e: Exception) {
            complete(StartupPrepared(null, "启动配置不可用，可在首页重试：${e.message.orEmpty()}"))
        }
    }
    private fun complete(value: StartupPrepared) {
        if (cleared || mutableState.value != StartupState.Initializing) return
        handler.removeCallbacks(timeout)
        mutableState.value = StartupState.Prepared(value)
    }
    override fun onCleared() {
        cleared = true
        handler.removeCallbacksAndMessages(null)
    }
    companion object {
        fun factory(application: Application, timeoutMs: Long = 15_000,
            initialize: ((StartupPrepared) -> Unit) -> Unit = { DemoStartup.prepare(application, it) },
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T {
                require(modelClass == DemoStartupViewModel::class.java)
                return DemoStartupViewModel(application, initialize, timeoutMs) as T
            }
        }
    }
}
