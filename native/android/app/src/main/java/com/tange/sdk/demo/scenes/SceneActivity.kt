package com.tange.sdk.demo.scenes

import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.tange.sdk.ad.TangeAds

/** Business data is local; advertising calls use the same SDK surface available to customers. */
abstract class SceneActivity : AppCompatActivity() {
    protected lateinit var content: LinearLayout
    private lateinit var events: TextView
    private val embedded = mutableListOf<EmbeddedSceneController>()
    protected abstract val sceneTitle: String
    protected abstract fun buildScene()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = FrameLayout(this)
        ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        val column = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(16), dp(12), dp(16), dp(12)) }
        root.addView(column, FrameLayout.LayoutParams(-1, -1))
        column.addView(TextView(this).apply { text = sceneTitle; textSize = 24f; setTextColor(0xff142d3d.toInt()) })
        column.addView(Button(this).apply { text = "返回"; setOnClickListener { finish() } })
        content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        column.addView(ScrollView(this).apply { addView(content) }, LinearLayout.LayoutParams(-1, 0, 1f))
        events = TextView(this).apply { textSize = 12f; setTextIsSelectable(true) }
        column.addView(ScrollView(this).apply { addView(events) }, LinearLayout.LayoutParams(-1, dp(130)))
        setContentView(root)
        if (this !is com.tange.sdk.demo.hotstart.HotStartDemoActivity && this !is com.tange.sdk.demo.hotstart.HotStartBlockedDemoActivity) text(if (TangeAds.isInitialized()) "已使用当前 SDK 配置；设备、消息和回放为本地示例。" else "可浏览业务页面；实际广告需先在首页完成 SDK 初始化。")
        buildScene()
    }
    protected fun text(value: String, size: Float = 15f): TextView = TextView(this).also {
        it.text = value; it.textSize = size; it.setPadding(0, dp(10), 0, dp(10)); content.addView(it)
    }
    protected fun button(title: String, action: () -> Unit): Button = Button(this).also {
        it.text = title; it.setOnClickListener { action() }; content.addView(it)
    }
    protected fun open(target: Class<*>, detail: Boolean = false) {
        startActivity(Intent(this, target).putExtra("detail", detail))
    }
    protected fun card(title: String, description: String, action: (() -> Unit)? = null) {
        val view = TextView(this).apply {
            text = "$title\n$description"; textSize = 16f; setPadding(dp(14), dp(16), dp(14), dp(16))
            setBackgroundColor(0xffedf3f6.toInt())
            if (action != null) { isClickable = true; setOnClickListener { action() } }
        }
        content.addView(view, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(10) })
    }
    internal fun adSlot(slot: SceneSlot): EmbeddedSceneController {
        text("广告位置 · ${slot.title}", 13f)
        val frame = FrameLayout(this).apply { visibility = View.GONE }
        content.addView(frame, LinearLayout.LayoutParams(-1, -2))
        val controller = EmbeddedSceneController(this, slot, frame, ::log)
        embedded += controller
        button("加载 / 刷新${slot.title}") { controller.load() }
        button("关闭${slot.title}") { controller.closeByUser() }
        return controller
    }
    protected fun loadInlineAds() = embedded.forEach { it.load() }
    internal fun log(message: String) {
        runOnUiThread { if (!isDestroyed) events.text = (events.text.toString() + "\n" + message).takeLast(7000) }
    }
    protected fun dp(value: Int) = (resources.displayMetrics.density * value).toInt()
    override fun onResume() { super.onResume(); embedded.forEach { it.onResume() } }
    override fun onPause() { embedded.forEach { it.onPause() }; super.onPause() }
    override fun onDestroy() { embedded.forEach { it.release() }; super.onDestroy() }
}

class ScenarioHubActivity : SceneActivity() {
    override val sceneTitle = "iCam365 广告业务场景"
    override fun buildScene() {
        text("选择场景后，由页面按钮触发广告。未开启的广告位会说明原因，业务页面仍可继续。")
        card("启动流程", "冷启动开屏、异常继续进入首页、切后台再返回的热启动广告。") { open(StartupSceneActivity::class.java) }
        card("设备列表与预览", "列表顶部 Banner / 原生、信息流原生、预览返回首页插屏。") { open(DeviceSceneActivity::class.java) }
        card("消息列表与详情", "消息顶部广告、列表原生、消息详情原生。") { open(MessageSceneActivity::class.java) }
        card("激励视频与回放", "预加载、解锁选定事件、领取 60 秒本地演示时长。") { open(RewardPlaybackSceneActivity::class.java) }
        text("原始广告位映射、展示间隔和加载超时来自当前配置。国内原预设没有激励视频，相关按钮会提示缺少配置。")
    }
}
