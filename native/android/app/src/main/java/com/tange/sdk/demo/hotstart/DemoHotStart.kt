package com.tange.sdk.demo.hotstart

import android.app.Application
import androidx.lifecycle.MutableLiveData
import com.tange.sdk.ad.hotstart.*
import com.tange.sdk.ad.TangeAds
import com.tange.sdk.demo.MainActivity
import com.tange.sdk.demo.R
import com.tange.sdk.demo.scenes.*
import com.tange.sdk.demo.startup.DemoPrivacy

/** Customer business conditions live in the app; SDK does not know any iCam365 Activity names. */
object DemoHotStart {
    lateinit var controller: HotStartAdController
        private set
    val events = MutableLiveData("全局热启动未开启，可在本页启用。")
    private var application: Application? = null
    private val history = ArrayDeque<String>()
    fun install(app: Application) {
        application = app
        controller = TangeAds.enableHotStart(app, HotStartHost { activity ->
            val hostPage = activity is MainActivity || activity is SceneActivity
            if (!DemoPrivacy.accepted(app) || !hostPage ||
                activity is HotStartBlockedDemoActivity || activity is RewardPlaybackSceneActivity ||
                FullscreenSceneLock.isHeld) null
            else HotStartOptions(minimumBackgroundMs = 3000,
                backgroundResource = R.drawable.demo_launch_background)
        }, HotStartListener { event ->
            val stage = when (event.stage) {
                HotStartStage.BACKGROUND -> "进入后台"
                HotStartStage.FOREGROUND -> "返回前台"
                HotStartStage.SKIPPED -> "本次跳过"
                HotStartStage.LOADING -> "预加载中"
                HotStartStage.READY -> "缓存就绪"
                HotStartStage.SHOWING -> "开始展示"
                HotStartStage.SHOWN -> "广告已展示，记录间隔"
                HotStartStage.CLICKED -> "广告点击"
                HotStartStage.FINISHED -> "本次请求结束"
            }
            history.addLast(listOf(stage, event.reason?.name.orEmpty(), event.message).filter { it.isNotEmpty() }.joinToString(" · "))
            while (history.size > 18) history.removeFirst()
            events.value = history.joinToString("\n")
        })
        TangeAds.setHotStartAllowed(controller, app.getSharedPreferences("demo_hot_start", 0).getBoolean("enabled", false))
    }
    fun enable(enabled: Boolean) {
        application?.getSharedPreferences("demo_hot_start", 0)?.edit()?.putBoolean("enabled", enabled)?.apply()
        TangeAds.setHotStartAllowed(controller, enabled)
    }
}
