package com.tange.sdk.demo.scenes

class MessageSceneActivity : SceneActivity() {
    private val detail get() = intent.getBooleanExtra("detail", false)
    override val sceneTitle get() = if (detail) "告警消息详情" else "告警消息列表"
    override fun buildScene() {
        if (detail) {
            card("客厅 · 检测到移动", "10:24:18 — 10:24:33\n示例消息，未连接业务服务器。")
            adSlot(SceneSlot.MESSAGE_DETAIL)
            button("查看激励回放示例") { open(RewardPlaybackSceneActivity::class.java) }
        } else {
            button("加载 / 刷新消息页广告") { loadInlineAds() }
            adSlot(SceneSlot.MESSAGE_BANNER)
            card("客厅 · 检测到移动", "10:24:18 · 点击查看详情") { open(MessageSceneActivity::class.java, true) }
            card("门口 · 有人经过", "09:16:02 · 点击查看详情") { open(MessageSceneActivity::class.java, true) }
            adSlot(SceneSlot.MESSAGE_NATIVE)
            card("客厅 · 声音告警", "08:42:11 · 点击查看详情") { open(MessageSceneActivity::class.java, true) }
        }
        text("刷新会释放旧素材；关闭广告后按配置间隔抑制重新加载。离开页面时转发暂停，销毁页面时释放广告。")
    }
}
