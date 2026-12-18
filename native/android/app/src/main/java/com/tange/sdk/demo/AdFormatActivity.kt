package com.tange.sdk.demo

import android.os.Bundle
import android.content.Intent
import android.app.AlertDialog
import android.graphics.drawable.GradientDrawable
import com.ihomeiot.icam.feat.advert.NativeTemplateSpec
import com.tange.sdk.demo.scenes.SdkLaunchDemoActivity
import android.view.View
import android.widget.*
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.ihomeiot.icam.feat.advert.NativeAdStyle
import com.tange.sdk.ad.TangeAds
import com.tange.sdk.ad.banner.BannerAdController
import com.tange.sdk.ad.interstitial.InterstitialAdController
import com.tange.sdk.ad.launch.LaunchOptions
import com.tange.sdk.ad.nativead.NativeAdController
import com.tange.sdk.ad.rewarded.RewardVideoController
import com.tange.sdk.demo.startup.DemoPrivacy
import com.tg.icam.core.feat.advert.AdType

internal enum class DemoFormat(val label: String, val type: AdType) {
    LAUNCH("冷启动开屏", AdType.SPLASH),
    INTERSTITIAL("插屏广告", AdType.INTERSTITIAL),
    REWARD("激励视频", AdType.REWARD_VIDEO),
    NATIVE("原生广告", AdType.NATIVE),
    BANNER("横幅广告", AdType.BANNER)
}

internal fun View.padSystemBars() {
    ViewCompat.setOnApplyWindowInsetsListener(this) { view, insets ->
        val safe = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
        view.setPadding(safe.left, safe.top, safe.right, safe.bottom)
        insets
    }
}

/** One screen owns its sessions. The SDK owns network requests, deadlines and display policy. */
open class AdFormatActivity : AppCompatActivity() {
    private lateinit var column: LinearLayout
    private lateinit var placement: EditText
    private lateinit var status: TextView
    private val mode get() = intent.getStringExtra("mode").orEmpty()
    private var interstitial: InterstitialAdController? = null
    private var reward: RewardVideoController? = null
    private var nativeAd: NativeAdController? = null
    private var banner: BannerAdController? = null
    private val history = ArrayDeque<String>()
    private val launch = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        report(it.data?.getStringExtra("reason") ?: "已返回")
    }

    private fun dp(value: Int) = (resources.displayMetrics.density * value).toInt()
    private fun label(value: String, size: Float = 15f) = TextView(this).apply {
        text = value
        textSize = size
        setTextColor(0xff1a1b21.toInt())
        setPadding(0, dp(10), 0, dp(10))
        column.addView(this)
    }
    private fun action(title: String, run: () -> Unit) = Button(this).apply {
        text = title
        isAllCaps = false
        setTextColor(0xff3459ae.toInt())
        backgroundTintList = null
        background = GradientDrawable().apply {
            cornerRadius = dp(24).toFloat(); setStroke(dp(1),0xff8c8f9a.toInt())
        }
        setOnClickListener { run() }
        column.addView(this, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10) })
    }
    private val businessId get() = placement.text.toString().trim()
    private fun report(vararg parts: String?) {
        if (isFinishing || isDestroyed) return
        history.addFirst(parts.filterNot { it.isNullOrBlank() }.joinToString(" · "))
        while (history.size > 5) history.removeLast()
        status.text = history.joinToString("\n")
    }
    private fun request(run: () -> Unit) {
        when {
            !DemoPrivacy.accepted(this) || !TangeAds.isInitialized() -> report("请先在首页同意并初始化 SDK")
            !TangeAds.isAdsEnabled(this) -> report("请在首页开启广告总开关")
            else -> run()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val format = DemoFormat.entries.firstOrNull {
            it.name == intent.getStringExtra("format") || it.type.value == intent.getStringExtra("type")
        }
            ?: return finish()
        column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(12), dp(20), dp(30))
        }
        setContentView(ScrollView(this).apply {
            padSystemBars()
            setBackgroundColor(0xfff8f9ff.toInt())
            addView(column)
        })
        val heading = when (format) {
            DemoFormat.LAUNCH -> when (mode) {
                "default" -> "SDK 默认启动页"
                "custom" -> "自定义开屏配置"
                else -> "SDK 原生全屏开屏"
            }
            DemoFormat.INTERSTITIAL -> "SDK 插屏广告 Demo"
            DemoFormat.REWARD -> "激励视频介绍"
            DemoFormat.NATIVE -> if (mode == "third") "第三原生广告验证" else "第二原生广告验证"
            else -> format.label
        }
        label("‹  $heading",22f).setOnClickListener { finish() }
        if (format == DemoFormat.NATIVE && mode != "third") action("第三原生广告验证") {
            startActivity(Intent(this,AdFormatActivity::class.java).putExtra("format",format.name)
                .putExtra("placement",businessId).putExtra("mode","third"))
        }
        val required = format == DemoFormat.REWARD
        label(if (format == DemoFormat.LAUNCH) "填写开屏广告位 ID，确定后再加载广告。展示结束后可继续修改。"
            else if (required) "加载成功后可播放激励视频，关闭后可查看奖励结果。" else
            "可填写业务广告位，留空使用 SDK 默认位。")
        placement = EditText(this).apply {
            setSingleLine()
            hint = if (required) "业务广告位（必填）" else "业务广告位（选填）"
            setText(intent.getStringExtra("placement") ?: DemoSession.placements[format.type].orEmpty())
            column.addView(this)
        }
        status = label("等待操作", 14f)
        when (format) {
            DemoFormat.LAUNCH -> launchControls()
            DemoFormat.INTERSTITIAL -> interstitialControls()
            DemoFormat.REWARD -> rewardControls()
            DemoFormat.NATIVE, DemoFormat.BANNER -> inlineControls(format)
        }
    }

    private fun launchControls() {
        label("留空使用默认广告位 YOUR_ANDROID_FALLBACK_SPLASH_ID",13f)
        val brand = EditText(this).apply { hint = "品牌文字"; setText("iCam365") }
        fun check(value: String) = CheckBox(this).apply { text = value; isChecked = true }
        val visible = check("显示品牌区")
        val logo = check("显示内置 Logo")
        val colors = Spinner(this).apply {
            adapter = ArrayAdapter(this@AdFormatActivity,android.R.layout.simple_spinner_dropdown_item,
                listOf("浅蓝","白色","深色"))
        }
        val top = CheckBox(this).apply { text = "品牌区位置 · 顶部" }
        val height = SeekBar(this).apply { max = 100; progress = 72 }
        val padding = SeekBar(this).apply { max = 20 }
        if (mode == "custom") {
            label("先调整布局，确定后再加载广告。返回此页可继续修改。")
            listOf(visible,brand,logo).forEach { column.addView(it) }
            label("页面背景")
            column.addView(colors); column.addView(top)
            label("品牌区高度"); column.addView(height)
            label("广告区边距"); column.addView(padding)
        }
        action("确定并展示广告") {
            request {
                val id = businessId.ifBlank { "YOUR_ANDROID_FALLBACK_SPLASH_ID" }
                if (mode == "default" || mode == "custom") {
                    launch.launch(Intent(this,SdkLaunchDemoActivity::class.java).putExtra("demoPlacement",id)
                        .putExtra("brand",brand.text.toString()).putExtra("visible",visible.isChecked)
                        .putExtra("top",top.isChecked).putExtra("height",height.progress)
                        .putExtra("padding",padding.progress).putExtra("logo",logo.isChecked)
                        .putExtra("background",colors.selectedItemPosition))
                } else TangeAds.showLaunch(this,LaunchOptions(placementId = id),launch)
            }
        }
    }

    private fun interstitialControls() {
        fun perform(show: Boolean) = request {
            val controller = interstitial ?: TangeAds.createInterstitial(this, businessId) {
                report(it.stage, it.reason, it.errorCode)
            }.also { interstitial = it; placement.isEnabled = false }
            if (show) TangeAds.showInterstitial(controller) else TangeAds.loadInterstitial(controller)
        }
        val auto = Switch(this).apply { text = "加载成功后立即展示"; isChecked = true }
        column.addView(auto)
        action("执行加载") { perform(auto.isChecked) }
        action("预加载 → 模拟设备预览 → 返回自动展示") {
            perform(false)
            if (interstitial != null) {
                val dialog = AlertDialog.Builder(this).setTitle("设备预览示例")
                    .setMessage("返回设备列表时，调用 TangeAds.showInterstitial。").setPositiveButton("返回",null).create()
                dialog.setOnDismissListener {
                    column.post { if (!isFinishing && !isDestroyed) interstitial?.let(TangeAds::showInterstitial) }
                }
                dialog.show()
            }
        }
        action("取消等待") { interstitial?.cancel() }
        action("释放并修改广告 ID") {
            interstitial?.let(TangeAds::releaseInterstitial)
            interstitial = null
            placement.isEnabled = true
            report("已释放")
        }
    }

    private fun rewardControls() {
        val count = label("本次奖励 0 次")
        val impression = label("",14f)
        var previous: Any? = null
        var rewards = 0
        lateinit var show: Button
        lateinit var load: Button
        load = action("加载激励视频") {
            request {
                if (businessId.isEmpty()) { report("请填写激励视频业务广告位"); return@request }
                impression.text = ""
                previous = TangeAds.getLastAdImpressionInfo(this,businessId)?.get("showId")
                val session = TangeAds.createRewardVideo(businessId)
                load.isEnabled = false
                reward = session
                placement.isEnabled = false
                report("加载中")
                TangeAds.loadRewardVideo(session, this) { result ->
                    if (reward !== session) return@loadRewardVideo
                    show.isEnabled = session.isReady
                    if (!session.isReady) {
                        load.isEnabled = true
                        reward = null
                        placement.isEnabled = true
                    }
                    report(result["reason"], result["errorCode"])
                }
            }
        }
        fun reset() {
            reward = null
            placement.isEnabled = true
            load.isEnabled = true
            show.isEnabled = false
        }
        show = action("展示激励视频") {
            request {
                val session = reward ?: return@request
                show.isEnabled = false
                TangeAds.showRewardVideo(session, this, {
                    if (reward === session) count.text = "本次奖励 " + (++rewards) + " 次"
                }) { result ->
                    if (reward !== session) return@showRewardVideo
                    val info = TangeAds.getLastAdImpressionInfo(this,businessId)
                    if (info != null && info["showId"] != previous) {
                        val names = mapOf("networkName" to "广告渠道","networkFirmId" to "渠道 ID",
                            "adSourceId" to "广告源 ID","topOnPlacementId" to "聚合广告位 ID","showId" to "展示 ID")
                        impression.text = "本次激励视频曝光信息\n" + names.entries.joinToString("\n") {
                            (key,title) -> "$title  ${info[key] ?: "未提供"}"
                        }
                    }
                    reset()
                    report(result["reason"]?.toString())
                }
            }
        }
        show.isEnabled = false
        action("取消并释放") {
            val session = reward
            reset()
            session?.let(TangeAds::cancelRewardVideo)
            report("已取消")
        }
    }

    private fun inlineControls(format: DemoFormat) {
        val isBanner = format == DemoFormat.BANNER
        val slot = FrameLayout(this)
        val styles = listOf(NativeAdStyle.TITLE_TOP_IMAGE_BOTTOM, NativeAdStyle.IMAGE_LEFT_TITLE_RIGHT,
            NativeAdStyle.MEDIA_WITH_FOOTER)
        val style = Spinner(this).apply {
            adapter = ArrayAdapter(this@AdFormatActivity, android.R.layout.simple_spinner_dropdown_item,
                listOf("标题在上", "图左文右", "媒体与底栏"))
        }
        val third = mode == "third"
        if (!isBanner && !third) {
            style.setSelection(1)
            column.addView(style)
        }
        val refresh = action("刷新广告") {
            request {
                if (slot.width <= 0) { report("请等待广告容器完成布局"); return@request }
                releaseInline()
                if (isBanner) {
                    banner = TangeAds.showBanner(this, slot, businessId, ::inlineEvent)
                } else {
                    nativeAd = TangeAds.showNativeAd(this, slot, businessId, styles[style.selectedItemPosition], ::inlineEvent)
                }
            }
        }
        action("移除广告") { releaseInline(); report("已移除") }
        column.addView(slot, LinearLayout.LayoutParams(-1, if (isBanner) dp(60) else -2))
        if (!isBanner) slot.post { if (!isDestroyed && !isFinishing) refresh.performClick() }
        if (!isBanner && !third) templateControls(slot)
    }

    private fun templateControls(slot: FrameLayout) {
        label("模板参数",18f)
        val editor = org.json.JSONObject(assets.open("demo-templates.json").bufferedReader().use { it.readText() })
        val presets = editor.getJSONArray("presets")
        val definitions = editor.getJSONArray("fields")
        val controls = linkedMapOf<String,EditText>()
        val preset = action("参数示例") {}
        val layout = Spinner(this).apply {
            adapter = ArrayAdapter(this@AdFormatActivity,android.R.layout.simple_spinner_dropdown_item,
                listOf("左图右文 imageLeft","上图下文 imageTop"))
        }
        column.addView(layout)
        for (i in 0 until definitions.length()) {
            val definition = definitions.getJSONObject(i)
            label(definition.getString("label"),13f)
            controls[definition.getString("key")] = EditText(this).apply { setSingleLine(); column.addView(this) }
        }
        val icon = CheckBox(this).apply { text = "显示图标 showIcon" }
        val advertiser = CheckBox(this).apply { text = "显示广告主 showAdvertiser" }
        column.addView(icon); column.addView(advertiser)
        fun fill(index: Int) {
            val sample = presets.getJSONObject(index)
            val values = sample.getJSONObject("values")
            layout.setSelection(sample.getInt("layout"))
            icon.isChecked = sample.getBoolean("icon"); advertiser.isChecked = sample.getBoolean("advertiser")
            controls.forEach { (key,field) -> field.setText(values.getString(key)) }
            preset.text = sample.getString("name")
        }
        fill(0)
        preset.setOnClickListener {
            val names = Array(presets.length()) { presets.getJSONObject(it).getString("name") }
            AlertDialog.Builder(this).setTitle("参数示例").setItems(names) { _,index -> fill(index) }.show()
        }
        action("确定并刷新广告") {
            request {
                val spec = runCatching {
                    val padding = mutableMapOf<String,Double>()
                    val values = mutableMapOf<String,Any>("padding" to padding,"showIcon" to icon.isChecked,
                        "showAdvertiser" to advertiser.isChecked,
                        "layout" to if (layout.selectedItemPosition == 0) "image_left" else "image_top")
                    for ((key,field) in controls) {
                        val text = field.text.toString().trim()
                        when {
                            key == "backgroundColor" -> values[key] = text.removePrefix("#").removePrefix("0x").toLong(16)
                            key.startsWith("padding") -> padding[key.removePrefix("padding").lowercase()] = text.toDouble()
                            else -> values[key] = text.toDouble()
                        }
                    }
                    NativeTemplateSpec.fromMap(values)
                }.getOrNull()
                (column.parent as ScrollView).smoothScrollTo(0,0)
                if (spec == null || !spec.isValid(slot.width / resources.displayMetrics.density.toDouble())) {
                    report("请检查模板数值和卡片高度"); return@request
                }
                releaseInline()
                nativeAd = NativeAdController(this,slot,::inlineEvent).also {
                    it.load(businessId,slot.width,15000,0,NativeAdStyle.IMAGE_LEFT_TITLE_RIGHT,spec)
                }
            }
        }
    }

    private fun inlineEvent(event: Map<String, Any>) {
        if (event["stage"] != "size") report(event["stage"]?.toString(), event["reason"]?.toString(),
            event["errorCode"]?.toString())
    }

    private fun releaseInline() {
        nativeAd?.let(TangeAds::releaseNativeAd)
        nativeAd = null
        banner?.let(TangeAds::releaseBanner)
        banner = null
    }

    override fun onDestroy() {
        interstitial?.let(TangeAds::releaseInterstitial)
        val session = reward
        reward = null
        session?.let(TangeAds::cancelRewardVideo)
        releaseInline()
        super.onDestroy()
    }
}
