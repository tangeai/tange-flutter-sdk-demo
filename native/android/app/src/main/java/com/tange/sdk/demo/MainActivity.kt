package com.tange.sdk.demo

import android.content.Intent
import android.os.Bundle
import android.text.InputType
import android.view.View
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import com.tange.sdk.ad.*
import com.tg.icam.core.feat.advert.*
import com.tange.sdk.demo.startup.DemoLaunchActivity
import com.tange.sdk.demo.startup.DemoPrivacy

internal object DemoSession {
    var placements: Map<AdType, String> = emptyMap()
    var appConfiguration: DemoAppConfiguration? = null
}

class MainActivity : AppCompatActivity() {
    private val fields = mutableMapOf<String, EditText>()
    private val demoButtons = mutableListOf<Button>()
    private lateinit var content: LinearLayout
    private lateinit var status: TextView
    private lateinit var initializeButton: Button
    private lateinit var remote: CheckBox
    private lateinit var usePreset: CheckBox
    private var preset: DemoLocalConfig? = null
    private lateinit var presetInfo: TextView
    private lateinit var consent: CheckBox
    private lateinit var personalized: CheckBox
    private lateinit var platform: Spinner
    private lateinit var appConfigurationInfo: TextView
    private val formats = linkedMapOf(AdType.SPLASH to "开屏", AdType.INTERSTITIAL to "插屏", AdType.BANNER to "Banner", AdType.NATIVE to "原生", AdType.REWARD_VIDEO to "激励视频")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        content = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(32, 32, 32, 40) }
        setContentView(ScrollView(this).apply {
            padSystemBars()
            setBackgroundColor(0xfff4f8f8.toInt())
            addView(content)
        })
        label("广告演示", 26f)
        label("Tange Ads   /   Android   ·   " + TangeAds.versionName(), 14f)
        appConfigurationInfo = label("", 14f)
        content.addView(Button(this).apply {
            text = "应用配置"
            setOnClickListener { startActivity(Intent(this@MainActivity, AppConfigurationActivity::class.java)) }
        })
        content.addView(Button(this).apply {
            text = "全局广告开关与远端配置"
            setOnClickListener { startActivity(Intent(this@MainActivity, AppAdConfigDemoActivity::class.java)) }
        })
        intent.getStringExtra(DemoLaunchActivity.EXTRA_STARTUP_RESULT)?.let { label(it, 14f) }
        consent = CheckBox(this).apply {
            text = "已完成隐私告知并获得广告 SDK 初始化所需同意"
            isChecked = DemoPrivacy.accepted(this@MainActivity)
        }; content.addView(consent)
        initializeButton = Button(this).apply { text = "初始化 SDK"; setOnClickListener { initializeSdk() } }; content.addView(initializeButton)
        status = label(if (TangeAds.isInitialized()) "SDK 已初始化，可以打开广告示例" else "等待初始化", 14f)
        label("广告场景", 19f)
        fun formatButton(format: DemoFormat) = Button(this).apply {
            text = format.label
            setOnClickListener {
                startActivity(Intent(this@MainActivity, AdFormatActivity::class.java)
                    .putExtra("format", format.name))
            }
        }
        val hot = Button(this).apply {
            text = "热启动开屏"
            setOnClickListener { startActivity(Intent(this@MainActivity, com.tange.sdk.demo.hotstart.HotStartDemoActivity::class.java)) }
        }
        val cards = listOf(formatButton(DemoFormat.LAUNCH), hot, formatButton(DemoFormat.INTERSTITIAL),
            formatButton(DemoFormat.REWARD), formatButton(DemoFormat.NATIVE), formatButton(DemoFormat.BANNER))
        cards.chunked(2).forEach { row ->
            content.addView(LinearLayout(this).apply {
                row.forEach { addView(it, LinearLayout.LayoutParams(0, -2, 1f)) }
            })
        }
        content.addView(Button(this).apply {
            text = "重新体验启动页广告"
            setOnClickListener {
                startActivity(Intent(this@MainActivity, DemoLaunchActivity::class.java))
                finish()
            }
        })
        content.addView(Button(this).apply {
            text = "业务场景 Demo"
            setOnClickListener { startActivity(Intent(this@MainActivity, com.tange.sdk.demo.scenes.ScenarioHubActivity::class.java)) }
        })
        val advanced = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
        content.addView(Button(this).apply {
            text = "展开高级配置与渠道示例"
            setOnClickListener {
                val open = advanced.visibility != View.VISIBLE
                advanced.visibility = if (open) View.VISIBLE else View.GONE
                text = if (open) "收起高级配置" else "展开高级配置与渠道示例"
            }
        })
        content.addView(advanced)
        content = advanced
        label("${BuildConfig.FLAVOR} · ${BuildConfig.VERSION_NAME}\n可使用本地 iCam365 配置或填写渠道参数。广告是否填充由渠道返回。", 14f)
        remote = CheckBox(this).apply { text = "从 Tange 后台获取配置（关闭则使用下方渠道配置）" }; content.addView(remote)
        usePreset = CheckBox(this).apply { text = "使用 iCam365 本地预设（保留全部广告位映射）" }; content.addView(usePreset)
        presetInfo = label("", 13f)
        label("广告渠道", 18f)
        platform = Spinner(this).apply { adapter = ArrayAdapter(this@MainActivity, android.R.layout.simple_spinner_dropdown_item, if (BuildConfig.FLAVOR == "gg") listOf("topon") else listOf("topon", "beizi")) }
        content.addView(platform)
        field("platformAppId", "渠道 appId", BuildConfig.platformAppId)
        field("platformAppKey", "渠道 appKey（TopOn 必填）", BuildConfig.platformAppKey, true)
        val defaults = mapOf(AdType.SPLASH to BuildConfig.splashId.ifBlank { com.tange.sdk.ad.launch.LaunchOptions().placementId }, AdType.INTERSTITIAL to BuildConfig.interstitialId, AdType.BANNER to BuildConfig.bannerId, AdType.NATIVE to BuildConfig.nativeId, AdType.REWARD_VIDEO to BuildConfig.rewardVideoId)
        formats.forEach { (type, title) -> field(type.value, "$title 广告位（预设/后台填业务 adId，手动填渠道 ID）", defaults[type].orEmpty()) }
        personalized = CheckBox(this).apply { text = "允许个性化广告" }; content.addView(personalized)
        formats.forEach { (type, title) ->
            val button = Button(this).apply {
                text = "$title 示例"
                isEnabled = TangeAds.isInitialized()
                setOnClickListener {
                    val id = DemoSession.placements[type]
                    if (id.isNullOrBlank()) status.text = "未配置 $title 广告位"
                    else startActivity(Intent(this@MainActivity, AdDemoActivity::class.java).putExtra("type", type.value).putExtra("placement", id))
                }
            }
            demoButtons += button; content.addView(button)
        }
        initializeButton.isEnabled = !TangeAds.isInitialized()
        preset = DemoLocalConfig.load(this, platform.selectedItem.toString())
        usePreset.isChecked = preset != null
        remote.isChecked = preset == null
        refreshPreset()
        usePreset.setOnCheckedChangeListener { _, checked ->
            if (checked) remote.isChecked = false
            refreshPreset()
        }
        remote.setOnCheckedChangeListener { _, checked ->
            if (checked) usePreset.isChecked = false
            refreshPreset()
        }
        platform.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                preset = DemoLocalConfig.load(this@MainActivity, platform.selectedItem.toString())
                refreshPreset()
            }
            override fun onNothingSelected(parent: AdapterView<*>?) = Unit
        }
    }
    override fun onResume() {
        super.onResume()
        renderAppConfiguration()
    }
    private fun renderAppConfiguration() {
        val saved = DemoAppConfigurationStore(this).load()
        val active = DemoSession.appConfiguration
        appConfigurationInfo.text = if (TangeAds.isInitialized() && active != null && active != saved) {
            "当前 SDK：\n${active.summary}\n\n已保存（重启生效）：\n${saved.summary}"
        } else "应用配置：\n${saved.summary}"
    }
    private fun label(text: String, size: Float) = TextView(this).also { it.text = text; it.textSize = size; it.setPadding(0, 12, 0, 12); content.addView(it) }
    private fun field(key: String, title: String, value: String, password: Boolean = false) {
        label(title, 13f)
        fields[key] = AutoCompleteTextView(this).apply {
            setSingleLine(true); setText(value); hint = title
            if (password) inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
            content.addView(this)
        }
    }
    private fun value(key: String) = fields.getValue(key).text.toString().trim()
    private fun refreshPreset() {
        val local = preset
        usePreset.isEnabled = local != null
        if (local == null) usePreset.isChecked = false
        val selected = local?.global?.list?.firstOrNull()
        val fromPreset = usePreset.isChecked && local != null
        fields.getValue("platformAppId").apply { setText(selected?.appId.orEmpty()); isEnabled = !fromPreset && !remote.isChecked }
        fields.getValue("platformAppKey").apply { setText(selected?.appKey.orEmpty()); isEnabled = !fromPreset && !remote.isChecked }
        if (local == null && platform.selectedItem == "topon") {
            fields.getValue("platformAppId").setText(BuildConfig.platformAppId)
            fields.getValue("platformAppKey").setText(BuildConfig.platformAppKey)
        }
        val manualDefaults = mapOf(AdType.SPLASH to BuildConfig.splashId.ifBlank { com.tange.sdk.ad.launch.LaunchOptions().placementId }, AdType.INTERSTITIAL to BuildConfig.interstitialId,
            AdType.BANNER to BuildConfig.bannerId, AdType.NATIVE to BuildConfig.nativeId, AdType.REWARD_VIDEO to BuildConfig.rewardVideoId)
        formats.forEach { (type, _) ->
            val entries = local?.placements(type).orEmpty()
            val preferred = entries.firstOrNull { it.adId == local?.demoPlacements?.get(type.value) } ?: entries.firstOrNull()
            val field = fields.getValue(type.value) as AutoCompleteTextView
            field.setText(if (fromPreset || remote.isChecked) preferred?.adId.orEmpty()
                else preferred?.thirdId ?: if (platform.selectedItem == "topon") manualDefaults[type].orEmpty() else "")
            val choices = entries.mapNotNull { if (fromPreset || remote.isChecked) it.adId else it.thirdId }.distinct()
            field.setAdapter(ArrayAdapter(this, android.R.layout.simple_dropdown_item_1line, choices))
            field.setOnClickListener { if (choices.isNotEmpty()) field.showDropDown() }
        }
        presetInfo.text = if (fromPreset) {
            val count = local.global.list.orEmpty().sumOf { it.list.orEmpty().size }
            val missing = formats.filterKeys { local.placements(it).isEmpty() }.values.joinToString("、")
            "${local.label}：已载入 $count 个映射。点击广告位输入框可选择。" +
                if (missing.isEmpty()) "" else "\n原配置未提供：$missing。"
        } else if (remote.isChecked) "后台模式：填写业务 adId，需后台为当前应用授权。" else "手动模式：使用渠道广告位 ID。"
    }
    private fun initializeSdk() {
        if (!consent.isChecked) {
            status.text = "请先确认已经完成隐私告知并取得同意"
            return
        }
        initializeButton.isEnabled = false
        status.text = "正在加载广告配置…"
        initializeSdkFromConfiguration()
    }
    private fun initializeSdkFromConfiguration() {
        try {
            val appConfiguration = DemoAppConfigurationStore(this).load()
            val ids = formats.keys.mapNotNull { type -> value(type.value).takeIf { it.isNotEmpty() }?.let { type to it } }.toMap()
            require(remote.isChecked || ids.isNotEmpty()) { "至少填写一个广告位 ID" }
            val source = if (remote.isChecked) AdConfigSource.GlobalRemote() else if (usePreset.isChecked) {
                val local = requireNotNull(preset) { "未找到当前渠道的本地配置" }
                ids.forEach { (type, id) -> require(local.placements(type).any { it.adId == id }) { "${formats[type]} 广告位不在本地配置中：$id" } }
                AdConfigSource.Provided(local.configuration())
            } else {
                val placements = ids.map { (type, id) -> AdPlacement(adId = id, adType = type.value, thirdId = id, showIntervalMs = 0, loadTimeoutMs = 15000) }
                AdConfigSource.Provided(AdConfiguration(
                    TGADConfigEntity(globalAdSwitch = 1, coldStartAdSwitch = 1, hotStartAdSwitch = 1,
                        list = listOf(AdPlatform(platform.selectedItem.toString(), value("platformAppId"), value("platformAppKey"), placements))),
                    TGAdBean(list = ids.values.toList())
                ))
            }
            val sceneMapping = if (usePreset.isChecked || remote.isChecked) preset?.scenePlacements else null
            status.text = "正在加载配置并初始化…"
            TangeAds.initialize(application, AdSdkOptions(
                appId = appConfiguration.appId, source = source,
                endpointOptions = appConfiguration.endpointOptions, packageName = appConfiguration.packageName,
                testMode = appConfiguration.testMode, personalizedAds = personalized.isChecked,
            ), object : AdInitCallback {
                override fun onSuccess(adsEnabled: Boolean) {
                    DemoSession.appConfiguration = appConfiguration
                    DemoPrivacy.accept(application)
                    DemoSession.placements = ids
                    com.tange.sdk.demo.scenes.SceneCatalog.configure(ids, sceneMapping)
                    if (isDestroyed) return
                    renderAppConfiguration()
                    status.text = if (adsEnabled) "SDK 初始化完成，选择广告场景" else "初始化完成，服务配置关闭了广告"
                    demoButtons.forEach { it.isEnabled = adsEnabled }
                }
                override fun onFailure(message: String) {
                    if (isDestroyed) return
                    status.text = "初始化失败：$message"; initializeButton.isEnabled = true
                }
            })
        } catch (e: Exception) { status.text = e.message; initializeButton.isEnabled = true }
    }
}
