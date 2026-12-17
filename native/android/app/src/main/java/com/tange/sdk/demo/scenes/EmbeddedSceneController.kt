package com.tange.sdk.demo.scenes

import android.app.Activity
import android.view.View
import android.widget.FrameLayout
import androidx.core.view.doOnLayout
import com.ihomeiot.icam.feat.advert.NativeAdStyle
import com.tange.sdk.ad.TangeAds
import com.tange.sdk.ad.banner.BannerAdController
import com.tange.sdk.ad.nativead.NativeAdController
import com.tg.icam.core.feat.advert.AdType

/** The host chooses the slot and close interval. SDK controllers own the ad views. */
internal class EmbeddedSceneController(
    private val activity: Activity,
    private val slot: SceneSlot,
    private val container: FrameLayout,
    private val log: (String) -> Unit,
) {
    private val prefs = activity.getSharedPreferences("demo_ad_scenes", 0)
    private val gate = SceneRequestGate()
    private var banner: BannerAdController? = null
    private var nativeAd: NativeAdController? = null
    private var resumed = false
    private var loaded = false

    fun load() {
        release()
        val p = SceneCatalog.placement(slot) ?: return log(SceneCatalog.unavailable(slot))
        val remaining = SceneIntervals.remaining(System.currentTimeMillis(), prefs.getLong("closed.${p.id}", 0), p.intervalMs)
        if (remaining > 0) return log("${slot.title}已关闭，还需 ${(remaining + 999) / 1000} 秒才能重新加载")
        val request = gate.begin()
        container.minimumHeight = (activity.resources.displayMetrics.density * if (p.type == AdType.NATIVE) 220 else 80).toInt()
        container.visibility = View.INVISIBLE
        // A failure may be synchronous. Save the handle before processing the event.
        fun event(data: Map<String, Any>) {
            container.post {
                if (!gate.active(request) || activity.isDestroyed || activity.isFinishing) return@post
                when (data["stage"]) {
                    "loaded", "shown" -> {
                        loaded = true
                        if (resumed) container.visibility = View.VISIBLE
                        if (data["stage"] == "shown") log("${slot.title}已展示")
                        else log("${slot.title}加载完成（${p.type.value}）")
                    }
                    "clicked" -> log("${slot.title}点击")
                    "closed" -> closeByUser()
                    "failed" -> {
                        log("${slot.title}加载失败 ${data["reason"]}，收起广告区")
                        release()
                    }
                }
            }
        }
        container.doOnLayout {
            if (!gate.active(request) || activity.isDestroyed || activity.isFinishing) return@doOnLayout
            if (p.type == AdType.NATIVE) {
                nativeAd = TangeAds.showNativeAd(activity, container, p.id, NativeAdStyle.TITLE_TOP_IMAGE_BOTTOM, ::event)
            } else {
                banner = TangeAds.showBanner(activity, container, p.id, ::event)
            }
        }
    }

    fun closeByUser() {
        SceneCatalog.placement(slot)?.let { prefs.edit().putLong("closed.${it.id}", System.currentTimeMillis()).apply() }
        release()
        log("${slot.title}已关闭，按原配置的展示间隔抑制重新加载")
    }

    fun onResume() {
        resumed = true
        if (loaded) container.visibility = View.VISIBLE
    }
    fun onPause() {
        resumed = false
        if (loaded) container.visibility = View.INVISIBLE
    }
    fun release() {
        gate.cancel()
        loaded = false
        nativeAd?.let(TangeAds::releaseNativeAd)
        nativeAd = null
        banner?.let(TangeAds::releaseBanner)
        banner = null
        container.visibility = View.GONE
    }
}
