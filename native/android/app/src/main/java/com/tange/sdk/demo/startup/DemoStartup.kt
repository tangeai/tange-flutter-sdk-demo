package com.tange.sdk.demo.startup

import android.app.Application
import android.content.Context
import com.tange.sdk.ad.*
import com.tange.sdk.ad.launch.LaunchOptions
import com.tange.sdk.demo.DemoAppConfigurationStore
import com.tange.sdk.demo.DemoSession
import com.tange.sdk.demo.scenes.SceneCatalog
import com.tange.sdk.ad.hotstart.HotStartOptions
import com.tange.sdk.demo.scenes.SceneSlot
import com.tg.icam.core.feat.advert.*

/** Consent belongs to the host; no ad initialization is performed by Application.onCreate. */
object DemoPrivacy {
    const val PREFERENCES = "demo_privacy"
    private const val VERSION = 1
    fun accepted(context: Context) = context.getSharedPreferences(PREFERENCES, 0).getInt("accepted_version", 0) == VERSION
    fun accept(context: Context) {
        context.getSharedPreferences(PREFERENCES, 0).edit().putInt("accepted_version", VERSION).apply()
    }
}

data class StartupPrepared(val options: LaunchOptions?, val message: String)

object DemoStartup {
    private fun configurePlacement() {
        val ids = mapOf(AdType.SPLASH to LaunchOptions().placementId).filterValues(String::isNotBlank)
        DemoSession.placements = ids
        SceneCatalog.configure(ids, mapOf(SceneSlot.COLD.key to LaunchOptions().placementId,
            SceneSlot.HOT.key to HotStartOptions().placementId))
    }

    /** Called only after consent. The callback may arrive after the launch Activity is recreated. */
    fun prepare(application: Application, completed: (StartupPrepared) -> Unit) {
        if (!DemoPrivacy.accepted(application)) {
            completed(StartupPrepared(null, "尚未同意广告初始化，已跳过启动广告"))
            return
        }
        configurePlacement()
        if (TangeAds.isInitialized()) {
            completed(currentPlacement())
            return
        }
        val appConfiguration = DemoAppConfigurationStore(application).load()
        TangeAds.initialize(application, AdSdkOptions(
            appId = appConfiguration.appId,
            source = AdConfigSource.GlobalRemote(),
            endpointOptions = appConfiguration.endpointOptions,
            packageName = appConfiguration.packageName,
            testMode = appConfiguration.testMode,
            personalizedAds = false,
        ), object : AdInitStatusCallback {
            override fun onSuccess(adsEnabled: Boolean) {
                DemoSession.appConfiguration = appConfiguration
                completed(if (adsEnabled) currentPlacement()
                    else StartupPrepared(null, "广告开关已关闭，已跳过启动广告"))
            }
            override fun onNotStarted(reason: String) {
                completed(StartupPrepared(null, "当前配置未启动广告 SDK，可在首页重试"))
            }
            override fun onFailure(message: String) {
                completed(StartupPrepared(null, "SDK 初始化失败，可在首页重试"))
            }
        })
    }

    private fun currentPlacement(): StartupPrepared {
        val placement = SceneCatalog.placement(SceneSlot.COLD)
            ?: return StartupPrepared(null, "冷启动广告位未配置或未开启，已进入首页")
        return StartupPrepared(LaunchOptions(loadTimeoutMs = placement.timeoutMs), "正在加载启动广告")
    }
}
