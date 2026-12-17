package com.tange.sdk.demo.hotstart

import com.tange.sdk.ad.TangeAds
import com.tg.icam.core.feat.advert.AdGlobalConfig
import com.tange.sdk.demo.scenes.SceneActivity
import com.tange.sdk.ad.hotstart.HotStartOptions

class HotStartDemoActivity : SceneActivity() {
    override val sceneTitle = "SDK 全局热启动"
    override fun buildScene() {
        text("初始化 SDK 后，直接启用，广告位由 SDK 内置；按 Home 至少等待 3 秒，再从最近任务返回。进入后台后预加载，返回时有有效缓存才展示；未就绪则跳过本次，不会稍后补弹。冷启动、页面跳转和旋转不会触发。广告类型、超时和展示间隔来自 /v2/ad/config。")
        val state = text("", 17f)
        fun status() {
            val id = HotStartOptions().placementId
            val config = AdGlobalConfig.getInstance()
            state.text = "全局热启动：${if (DemoHotStart.controller.isEnabled) "开启" else "关闭"}\n" +
                "热启广告 ID：${id.ifBlank { "未设置" }}\n" +
                if (TangeAds.isInitialized() && id.isNotBlank())
                    "类型：${config.getAdType(id)?.value ?: "未配置"}，展示间隔：${config.getShowInterval(id) / 1000} 秒\n服务端热启开关：${config.isHotStartAdEnabled()}"
                else "请先在首页初始化 SDK"
        }
        status()
        button("启用全局热启动广告") {
            DemoHotStart.enable(true); status()
            if (!TangeAds.isInitialized()) log("请先在首页同意并初始化 SDK；当前只注册观察，不请求广告")
        }
        button("暂停全局热启动广告") { DemoHotStart.enable(false); status() }
        button("预加载热启动广告") {
            log(if (DemoHotStart.controller.preload(this)) "已复用缓存或开始预加载" else "未预加载：请检查开关、初始化、配置及业务条件")
        }
        button("切到后台，再从最近任务返回") { moveTaskToBack(true) }
        button("下一次返回不展示广告") {
            TangeAds.suppressNextHotStart(DemoHotStart.controller); log("下一次后台返回会跳过，适用于外部支付/文件选择/广告落地页")
        }
        button("进入受限页面（模拟登录 / 扫码 / 通话）") { open(HotStartBlockedDemoActivity::class.java) }
        text("广告处理中可用 controller.isBusy 延后运营弹窗；真实广告的加载、填充和展示取决于渠道后台及签名。", 13f)
        val details = text("", 13f)
        DemoHotStart.events.observe(this) { details.text = it }
    }
}

class HotStartBlockedDemoActivity : SceneActivity() {
    override val sceneTitle = "受限业务页面"
    override fun buildScene() {
        text("此页模拟登录、扫码或通话。宿主 optionsFor() 对该页返回 null；切后台再回来不会展示热启广告。")
        button("切到后台，再从最近任务返回") { moveTaskToBack(true) }
        val details = text("", 13f)
        DemoHotStart.events.observe(this) { details.text = it }
    }
}
