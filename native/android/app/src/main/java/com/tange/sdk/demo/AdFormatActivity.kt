package com.tange.sdk.demo

import android.os.Bundle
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
        setTextColor(0xff183d44.toInt())
        setPadding(0, dp(10), 0, dp(10))
        column.addView(this)
    }
    private fun action(title: String, run: () -> Unit) = Button(this).apply {
        text = title
        isAllCaps = false
        setOnClickListener { run() }
        column.addView(this, LinearLayout.LayoutParams(-1, -2))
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
            setBackgroundColor(0xfff4f8f8.toInt())
            addView(column)
        })
        action("返回广告演示") { finish() }
        label(format.label, 25f)
        val required = format == DemoFormat.REWARD
        label(if (required) "填写业务广告位，加载就绪后再展示。仅奖励回调计入奖励。" else
            "可填写业务广告位，留空使用 SDK 默认位。")
        placement = EditText(this).apply {
            setSingleLine()
            hint = if (required) "业务广告位（必填）" else "业务广告位（选填）"
            setText(intent.getStringExtra("placement") ?: DemoSession.placements[format.type].orEmpty())
            column.addView(this)
        }
        status = label("等待操作", 14f)
        when (format) {
            DemoFormat.LAUNCH -> action("展示全屏开屏") {
                request {
                    val options = businessId.takeIf { it.isNotEmpty() }?.let { LaunchOptions(placementId = it) }
                        ?: LaunchOptions()
                    TangeAds.showLaunch(this, options, launch)
                }
            }
            DemoFormat.INTERSTITIAL -> interstitialControls()
            DemoFormat.REWARD -> rewardControls()
            DemoFormat.NATIVE, DemoFormat.BANNER -> inlineControls(format)
        }
    }

    private fun interstitialControls() {
        fun perform(show: Boolean) = request {
            val controller = interstitial ?: TangeAds.createInterstitial(this, businessId) {
                report(it.stage, it.reason, it.errorCode)
            }.also { interstitial = it; placement.isEnabled = false }
            if (show) TangeAds.showInterstitial(controller) else TangeAds.loadInterstitial(controller)
        }
        action("预加载") { perform(false) }
        action("展示插屏") { perform(true) }
        action("取消等待") { interstitial?.cancel() }
        action("释放并更换广告位") {
            interstitial?.let(TangeAds::releaseInterstitial)
            interstitial = null
            placement.isEnabled = true
            report("已释放")
        }
    }

    private fun rewardControls() {
        val count = label("本次奖励 0 次")
        var rewards = 0
        lateinit var show: Button
        lateinit var load: Button
        load = action("加载激励视频") {
            request {
                if (businessId.isEmpty()) { report("请填写激励视频业务广告位"); return@request }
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
        if (!isBanner) column.addView(style)
        action("加载并展示 / 刷新") {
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
