package com.tange.sdk.demo.hotstart

import com.tange.sdk.ad.TangeAds
import com.tange.sdk.demo.scenes.SceneActivity

class HotStartDemoActivity : SceneActivity() {
    override val sceneTitle = "热启动广告 Demo"
    override fun buildScene() {
        text("体验热启动广告",22f)
        text("普通页面默认开启热启。应用在后台停留至少 3 秒，再回到前台，才会触发热启检查。")
        button("切到后台，再从最近任务返回") { moveTaskToBack(true) }
        button("进入不展示热启广告的页面") { open(HotStartBlockedDemoActivity::class.java) }
        button("下一次返回不展示广告") {
            TangeAds.suppressNextHotStart(DemoHotStart.controller)
            log("下一次后台返回会跳过")
        }
        text("热启监听由 App 默认开启，返回首页后仍然生效")
        text("最近事件",18f)
        val details = text("", 13f)
        DemoHotStart.events.observe(this) { details.text = it }
    }
}

class HotStartBlockedDemoActivity : SceneActivity() {
    override val sceneTitle = "本页已屏蔽热启广告"
    override fun buildScene() {
        text("此页模拟登录、扫码或通话。宿主 optionsFor() 对该页返回 null；切后台再回来不会展示热启广告。")
        button("切到后台，再从最近任务返回") { moveTaskToBack(true) }
        val details = text("", 13f)
        DemoHotStart.events.observe(this) { details.text = it }
    }
}
