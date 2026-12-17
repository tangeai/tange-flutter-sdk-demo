package com.tange.sdk.demo.scenes

import com.tange.sdk.ad.TangeAds
import com.tg.icam.core.feat.advert.AdGlobalConfig
import com.tange.sdk.ad.interstitial.InterstitialAdController

class DeviceSceneActivity : SceneActivity() {
    override val sceneTitle = "设备列表"
    private var returningFromPreview = false
    private var interstitial: InterstitialAdController? = null
    override fun buildScene() {
        text("开启本页广告后预加载首页插屏；点击设备进入预览，返回时尝试展示。展示间隔未到或无填充时继续浏览列表。")
        button("加载本页广告并预加载返回插屏") { loadInlineAds(); loadInterstitial(false) }
        button("加载后直接展示插屏（autoShow=true）") { loadInterstitial(true) }
        adSlot(SceneSlot.DEVICE_BANNER)
        card("客厅摄像机", "在线 · 点击进入预览") { preview() }
        card("门口摄像机", "在线 · 点击进入预览") { preview() }
        adSlot(SceneSlot.DEVICE_NATIVE)
        card("书房摄像机", "离线 · 本地示例")
        button("查看告警消息") { open(MessageSceneActivity::class.java) }
    }
    private fun preview() { returningFromPreview = true; open(PreviewSceneActivity::class.java) }
    override fun onResume() {
        super.onResume()
        if (returningFromPreview) {
            returningFromPreview = false
            val anyShow = TangeAds.isInitialized() &&
                AdGlobalConfig.getInstance().tgAdBean?.anyShow("device_list_interstitial") == true
            if (anyShow || interstitial?.isReady == true) {
                // ActivityLifecycleCallbacks marks the host resumed after onResume returns.
                window.decorView.post { if (!isFinishing && !isDestroyed) loadInterstitial(true) }
            } else log("预加载未就绪且配置不允许返回时再加载，直接恢复设备列表")
        }
    }
    private fun loadInterstitial(autoShow: Boolean) {
        val placement = SceneCatalog.placement(SceneSlot.HOME) ?: return log(SceneCatalog.unavailable(SceneSlot.HOME))
        if (interstitial?.placementId != placement.id) {
            interstitial?.let(TangeAds::releaseInterstitial)
            interstitial = TangeAds.createInterstitial(this, placement.id) { log("插屏 ${it.stage} ${it.reason.orEmpty()}") }
        }
        val session = interstitial ?: return
        if (autoShow) TangeAds.showInterstitial(session, placement.timeoutMs)
        else TangeAds.loadInterstitial(session, placement.timeoutMs)
    }
    override fun onDestroy() { interstitial?.let(TangeAds::releaseInterstitial); super.onDestroy() }
}

class PreviewSceneActivity : SceneActivity() {
    override val sceneTitle = "设备预览"
    override fun buildScene() {
        card("客厅摄像机 · 演示画面", "此页面只演示广告位置与页面返回，不连接真实摄像机。")
        val bottomAd = adSlot(SceneSlot.PREVIEW)
        button("模拟进入全屏：释放底部广告") {
            bottomAd.release()
            open(PreviewFullscreenSceneActivity::class.java)
        }
        button("返回设备列表并检查插屏") { finish() }
    }
}

class PreviewFullscreenSceneActivity : SceneActivity() {
    override val sceneTitle = "全屏预览"
    override fun buildScene() { card("全屏演示区域", "此页不放置广告。返回竖屏页面后可重新加载底部广告。") }
}
