package com.tange.sdk.demo.scenes

import android.app.Activity
import android.os.Handler
import android.os.Looper
import com.tange.sdk.ad.TangeAds
import com.tange.sdk.ad.rewarded.RewardVideoController

/** The host controls playback access. Only the SDK reward callback grants a credit. */
internal class RewardSceneController(private val activity: Activity, private val log: (String) -> Unit) {
    private val handler = Handler(Looper.getMainLooper())
    private val session = RewardVideoAdSession(
        scheduler = object : RewardVideoAdSession.Scheduler {
            override fun execute(action: () -> Unit) { if (Looper.myLooper() == Looper.getMainLooper()) action() else handler.post { action() } }
            override fun schedule(delayMs: Long, action: () -> Unit): () -> Unit {
                val task = Runnable { action() }; handler.postDelayed(task, delayMs)
                return { handler.removeCallbacks(task) }
            }
        },
        createAdvert = { _: Activity, events -> create(events) },
        isHostValid = { !it.isFinishing && !it.isDestroyed },
        isEnabled = { SceneCatalog.placement(SceneSlot.REWARD) != null },
        timeoutMs = { (SceneCatalog.placement(SceneSlot.REWARD)?.timeoutMs ?: 15000).toLong().coerceAtLeast(7000) },
        errorText = { when (it) {
            RewardVideoAdSession.Error.DISABLED -> SceneCatalog.unavailable(SceneSlot.REWARD)
            RewardVideoAdSession.Error.BUSY -> "激励请求正在处理"
            RewardVideoAdSession.Error.TIMEOUT -> "激励广告加载或展示超时"
            else -> "激励广告暂不可用"
        } },
        log = log,
    )
    fun preload() = session.preLoad(activity)
    fun show(onReward: () -> Unit, result: (Boolean, String?) -> Unit) {
        if (session.isShowing || pending) { log("请等待当前激励请求完成"); return }
        if (!FullscreenSceneLock.acquire(this)) { log("另一全屏广告正在处理"); result(false, "广告忙碌"); return }
        pending = true
        session.show(activity, onReward) { rewarded, error ->
            pending = false; FullscreenSceneLock.release(this); result(rewarded, error)
        }
    }
    private var pending = false
    private fun create(events: RewardVideoAdSession.Events): RewardVideoAdSession.Advert<Activity>? {
        val id = SceneCatalog.placement(SceneSlot.REWARD)?.id ?: return null
        return object : RewardVideoAdSession.Advert<Activity> {
            private var video: RewardVideoController? = null
            override val managesDeadlines = true
            override fun isReady() = video?.isReady == true

            override fun load(host: Activity, timeoutMs: Long) {
                close()
                val current = TangeAds.createRewardVideo(id)
                video = current
                TangeAds.loadRewardVideo(current, host) { result ->
                    if (video !== current) return@loadRewardVideo
                    if (current.isReady) {
                        log("激励广告预加载完成")
                        events.onLoaded()
                    } else events.onFailed(result["reason"])
                }
            }

            override fun show(host: Activity) {
                val current = video ?: return events.onFailed("请先加载激励视频")
                if (!events.canShow()) return events.onFailed("当前页面不可展示")
                TangeAds.showRewardVideo(current, host, onReward = {
                    if (video === current) events.onReward()
                }) { result ->
                    if (video !== current) return@showRewardVideo
                    video = null
                    if (result["reason"] == "closed") events.onClosed()
                    else events.onFailed(result["reason"] as? String)
                }
            }

            override fun close() {
                val current = video
                video = null
                current?.let(TangeAds::cancelRewardVideo)
            }
        }
    }
    fun close() {
        // onPause/onStop can be caused by the ad itself; cancel only on actual page destruction.
        session.cancel(activity); session.close(); pending = false; FullscreenSceneLock.release(this)
    }
}
