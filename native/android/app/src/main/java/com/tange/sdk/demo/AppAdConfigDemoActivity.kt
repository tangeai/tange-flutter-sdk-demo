package com.tange.sdk.demo

import android.os.Bundle
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.appcompat.widget.SwitchCompat
import com.tange.sdk.ad.TangeAds
import com.tg.icam.core.feat.advert.AdGlobalConfig

/** Demonstrates the persisted SDK master switch and the installed /v2/ad/config state. */
class AppAdConfigDemoActivity : AppCompatActivity() {
    private lateinit var status: TextView
    private lateinit var rules: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
        }
        setContentView(ScrollView(this).apply { addView(content) })
        status = TextView(this).apply {
            textSize = 20f
            text = if (TangeAds.isInitialized()) "全局广告开关" else "请先返回首页初始化 SDK"
        }.also(content::addView)
        TextView(this).apply {
            text = "开关由 SDK 持久化，默认开启；每次初始化先读取缓存。实际可展示状态还必须满足 /v2/ad/config 的总开关、冷/热启动开关和广告位开关。"
            setPadding(0, 20, 0, 20)
        }.also(content::addView)
        SwitchCompat(this).apply {
            text = "广告总开关（立即生效，重启后保留）"
            isChecked = TangeAds.isAdsEnabled(this@AppAdConfigDemoActivity)
            setOnCheckedChangeListener { _, enabled ->
                TangeAds.setAdsEnabled(this@AppAdConfigDemoActivity, enabled)
                renderRules()
            }
        }.also(content::addView)
        rules = TextView(this).apply { setPadding(0, 20, 0, 20) }.also(content::addView)
        renderRules()
    }

    private fun renderRules() {
        val enabled = TangeAds.isAdsEnabled(this)
        val config = AdGlobalConfig.getInstance()
        val placements = config.getPlatformList().orEmpty().filterNotNull()
            .flatMap { it.list.orEmpty() }
        rules.text = "SDK 全局开关：${if (enabled) "开启" else "关闭"}（已保存）\n" +
            "/v2/ad/config 总开关：${if (config.isServerEnable()) "开启" else "关闭"}\n" +
            "冷启动开关：${if (config.isColdStartAdEnabled()) "开启" else "关闭"}\n" +
            "热启动开关：${if (config.isHotStartAdEnabled()) "开启" else "关闭"}\n\n" +
            placements.joinToString("\n") {
                "${it.adType}: ${it.adId} · ${if (it.switch == 1) "开启" else "关闭"}"
            }.ifEmpty { "没有可用广告位" }
    }
}
