package com.tange.sdk.demo

import android.app.AlertDialog
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.InputType
import android.text.method.PasswordTransformationMethod
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.*
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.swiperefreshlayout.widget.SwipeRefreshLayout
import com.ihomeiot.icam.feat.advert.NativeAdStyle
import com.tange.sdk.ad.*
import com.tange.sdk.ad.banner.BannerAdController
import com.tange.sdk.ad.diagnostics.TangeDiagnostics
import com.tange.sdk.ad.interstitial.InterstitialAdController
import com.tange.sdk.ad.launch.LaunchOptions
import com.tange.sdk.ad.nativead.NativeAdController
import com.tange.sdk.demo.hotstart.DemoHotStart
import com.tange.sdk.demo.hotstart.HotStartDemoActivity
import com.tange.sdk.demo.startup.DemoPrivacy
import com.tg.icam.core.feat.advert.AdType
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

internal object DemoSession {
    var placements: Map<AdType, String> = emptyMap()
    var appConfiguration: DemoAppConfiguration? = null
}

class MainActivity : AppCompatActivity() {
    private lateinit var host: DemoHost
    private lateinit var root: LinearLayout
    private lateinit var body: LinearLayout
    private lateinit var bar: LinearLayout
    private lateinit var scroll: ScrollView
    private lateinit var refresh: SwipeRefreshLayout
    private lateinit var notice: TextView
    private var ready = false
    private var busy = false
    private var tab = -1
    private var visit = 0
    private var status = ""
    private var deviceDialog: android.app.Dialog? = null
    private var inline: NativeAdController? = null
    private var banner: BannerAdController? = null
    private var interstitial: InterstitialAdController? = null
    private val pictures = Executors.newFixedThreadPool(2)
    private val accent = 0xff2f6bff.toInt()
    private val primary = 0xff3459ae.toInt()
    private val secondary = 0xff697386.toInt()

    private val cold = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        if (host.user != null && ready) {
            status = "冷启动广告结束 · " + (it.data?.getStringExtra("reason") ?: "已返回")
            home(0)
        }
    }
    private val manual = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        status = "开屏自渲染 · " + (it.data?.getStringExtra("reason") ?: "已返回")
        if (tab == 1) home(1)
    }
    private val configure = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        if (host.config != DemoAppConfigurationStore(this).load()) {
            val restart = ready || TangeAds.isInitialized()
            logout()
            host.close()
            host = DemoHost(application)
            if (restart) {
                startActivity(Intent(this,ConfigurationRestartActivity::class.java)
                    .putExtra(ConfigurationRestartActivity.EXTRA_PID,android.os.Process.myPid()))
                finish()
            } else login()
        }
    }

    private fun dp(value: Int) = (resources.displayMetrics.density * value).toInt()
    private fun params(width: Int = -1, height: Int = -2, weight: Float = 0f) =
        LinearLayout.LayoutParams(width,height,weight)
    private fun shape(color: Int, radius: Int = 12, stroke: Boolean = false) = GradientDrawable().apply {
        setColor(color); cornerRadius = dp(radius).toFloat()
        if (stroke) setStroke(dp(1),0xff8c8f9a.toInt())
    }
    private fun column() = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
    private fun row() = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }
    private fun label(value: String, size: Int = 15, center: Boolean = false) = TextView(this).apply {
        text = value; textSize = size.toFloat(); setTextColor(if (size < 15) secondary else 0xff1a1b21.toInt())
        if (size >= 24) setTypeface(null,Typeface.BOLD)
        if (center) gravity = Gravity.CENTER
        setPadding(0,dp(5),0,dp(5))
    }
    private fun button(title: String, filled: Boolean = false, tap: () -> Unit) = Button(this).apply {
        text = title; isAllCaps = false; textSize = 15f
        setTextColor(if (filled) Color.WHITE else primary)
        backgroundTintList = null
        background = shape(if (filled) primary else Color.TRANSPARENT,28,!filled)
        stateListAnimator = null
        layoutParams = params().apply { topMargin = dp(10) }
        setPadding(dp(10),dp(10),dp(10),dp(10))
        setOnClickListener { tap() }
    }
    private fun TextView.enabledWhen(allowed: Boolean): TextView {
        isEnabled = allowed; alpha = if (allowed) 1f else .38f
        return this
    }
    private fun field(name: String, initial: String = "") = EditText(this).apply {
        hint = name; setText(initial); isSingleLine = true; textSize = 16f
        isSaveEnabled = false
        backgroundTintList = null; background = shape(Color.WHITE,12,true)
        setPadding(dp(14),0,dp(10),0)
        layoutParams = params(-1,dp(56))
    }
    private fun icon(name: String, image: Int, allowed: Boolean = true, tap: () -> Unit) {
        bar.addView(ImageButton(this).apply {
            setImageResource(image); contentDescription = name; setColorFilter(0xff34363e.toInt())
            if (android.os.Build.VERSION.SDK_INT >= 26) tooltipText = name
            setBackgroundColor(Color.TRANSPARENT); isEnabled = allowed; alpha = if (allowed) 1f else .35f
            setOnClickListener { tap() }
        },params(dp(44),dp(48)))
    }

    private fun page(title: String) {
        visit++
        releaseAds()
        root = column().apply { padSystemBars(); setBackgroundColor(0xfff8f9ff.toInt()) }
        bar = row().apply { setPadding(dp(16),dp(4),dp(8),dp(4)) }
        bar.addView(label(title,21),params(0,-2,1f))
        root.addView(bar)
        body = column().apply { setPadding(dp(24),dp(14),dp(24),dp(28)) }
        scroll = ScrollView(this).apply { addView(body); isFillViewport = true }
        refresh = SwipeRefreshLayout(this).apply { addView(scroll); isEnabled = false }
        root.addView(refresh,params(-1,0,1f))
        setContentView(root)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        host = DemoHost(application)
        DemoHotStart.enable(false)
        page("")
        body.addView(label("正在自动登录…",17,true))
        host.restore { result ->
            when {
                result.exceptionOrNull() is LoginExpired -> logout("登录已失效，请重新登录")
                result.isFailure -> {
                    page("")
                    body.addView(label("登录校验暂不可用，请重试"))
                    body.addView(button("重试",true) { recreate() })
                    body.addView(button("退出登录") { logout() })
                }
                result.getOrNull() != null -> initialize(savedInstanceState == null)
                else -> login()
            }
        }
    }

    private fun policy(privacy: Boolean) {
        host.policy(privacy) { result ->
            val uri = result.getOrNull()
            if (uri == null || runCatching { startActivity(Intent(Intent.ACTION_VIEW,uri)) }.isFailure)
                Toast.makeText(this,"无法打开协议，请稍后重试",Toast.LENGTH_SHORT).show()
        }
    }
    private fun consent(check: CheckBox) {
        val links = column()
        links.addView(button("阅读《用户协议》") { policy(false) })
        links.addView(button("阅读《隐私政策》") { policy(true) })
        AlertDialog.Builder(this).setTitle("用户协议与隐私政策")
            .setMessage("欢迎使用 iCam365 广告演示应用。\n\n为提供账号登录和广告演示服务，我们会处理你主动填写的账号信息，并在你同意后按需初始化广告 SDK。\n\n未同意前，不会登录、初始化广告 SDK 或请求广告。")
            .setView(links).setCancelable(false).setNegativeButton("不同意",null)
            .setPositiveButton("同意并继续") { _,_ -> DemoPrivacy.accept(this); check.isChecked = true }.show()
    }

    private fun login(error: String = "") {
        tab = -1; busy = false
        page("")
        bar.addView(label(host.config.environment.label,15).apply {
            setTextColor(primary); setPadding(dp(12),dp(14),dp(12),dp(14))
            setOnClickListener { if (!busy) openConfiguration() }
        })
        body.gravity = Gravity.CENTER_VERTICAL
        body.setPadding(dp(28),dp(16),dp(28),dp(32))
        body.addView(ImageView(this).apply {
            background = shape(accent,22); setImageResource(android.R.drawable.presence_video_online)
            setColorFilter(Color.WHITE); setPadding(dp(16),dp(16),dp(16),dp(16))
        },params(dp(76),dp(76)).apply { gravity = Gravity.CENTER_HORIZONTAL; bottomMargin = dp(20) })
        body.addView(label("欢迎登录",30,true))
        body.addView(label("Tange·广告SDK演示",15,true).apply { setTextColor(secondary) })
        val area = field("区号","86").apply {
            inputType = InputType.TYPE_CLASS_NUMBER
            contentDescription = "国家或地区区号"
        }
        val account = field("手机号或邮箱").apply { inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS }
        body.addView(row().apply {
            addView(area,params(dp(80),dp(56)).apply { marginEnd = dp(12) })
            addView(account,params(0,dp(56),1f))
        },params().apply { topMargin = dp(30); bottomMargin = dp(16) })
        val password = field("密码").apply { inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD }
        body.addView(FrameLayout(this).apply {
            password.setPadding(dp(14),0,dp(52),0)
            addView(password,FrameLayout.LayoutParams(-1,dp(56)))
            addView(ImageButton(this@MainActivity).apply {
                setImageResource(android.R.drawable.ic_menu_view); setBackgroundColor(0); contentDescription = "显示或隐藏密码"
                setColorFilter(secondary)
                setOnClickListener {
                    password.transformationMethod = if (password.transformationMethod == null) PasswordTransformationMethod.getInstance() else null
                    password.setSelection(password.length())
                }
            },FrameLayout.LayoutParams(dp(48),dp(48),Gravity.END or Gravity.CENTER_VERTICAL))
        })
        val agreed = CheckBox(this).apply {
            text = "我已阅读并同意"; textSize = 13f; isChecked = DemoPrivacy.accepted(context)
            setOnClickListener {
                if (!DemoPrivacy.accepted(context)) { isChecked = false; consent(this) }
            }
        }
        body.addView(row().apply {
            gravity = Gravity.CENTER
            addView(agreed); addView(label("用户协议",13).apply { setTextColor(primary); setOnClickListener { policy(false) } })
            addView(label(" 和 ",13))
            addView(label("隐私政策",13).apply { setTextColor(primary); setOnClickListener { policy(true) } })
        },params().apply { topMargin = dp(12) })
        notice = label(error,14).apply { setTextColor(0xffba1a1a.toInt()) }
        body.addView(notice)
        fun submit(scan: Boolean) {
            if (busy) return
            if (!DemoPrivacy.accepted(this)) return consent(agreed)
            if (!agreed.isChecked) { notice.text = "请先阅读并勾选用户协议和隐私政策"; return }
            val name = account.text.toString().trim()
            val code = area.text.toString().trim()
            if (!scan && (name.isEmpty() || password.text.isEmpty())) { notice.text = "请输入手机号或邮箱及密码"; return }
            if (!scan && !code.matches(Regex("[0-9]{1,4}"))) { notice.text = "区号无效"; return }
            busy = true; notice.text = "正在登录…"
            val done: (Result<DemoIdentity?>) -> Unit = { result ->
                busy = false; notice.text = if (result.isFailure) "登录失败，请检查登录信息或网络" else ""
                if (result.getOrNull() != null) { password.text.clear(); initialize(false) }
            }
            if (scan) host.scan(this,done) else host.login(name,password.text.toString(),code,done)
        }
        password.imeOptions = android.view.inputmethod.EditorInfo.IME_ACTION_DONE
        password.setOnEditorActionListener { _, action, _ ->
            if (action == android.view.inputmethod.EditorInfo.IME_ACTION_DONE) { submit(false); true } else false
        }
        body.addView(button("登录",true) { submit(false) })
        body.addView(button("扫描调试二维码") { submit(true) })
        body.addView(label("登录成功后安全保存身份，下次启动恢复登录",12,true))
        if (!DemoPrivacy.accepted(this)) consent(agreed)
    }
    private fun initialize(restored: Boolean) {
        val user = host.user ?: return
        if (!DemoPrivacy.accepted(this) || busy) return
        busy = true
        page("")
        body.addView(label("正在初始化",17,true))
        TangeAds.setAdImpressionRecordingEnabled(application,true)
        TangeAds.updateUserInfo(application,user.id,user.token)
        fun finishInit(success: Boolean) {
            if (isDestroyed || isFinishing || host.user !== user) return
            ready = success; busy = false
            status = if (success) "初始化成功" else "广告初始化失败，请重试"
            if (success) DemoSession.appConfiguration = host.config
            if (restored && success && TangeAds.isAdsEnabled(this)) TangeAds.showLaunch(this,LaunchOptions(),cold)
            else home(0)
        }
        if (TangeAds.isInitialized()) { finishInit(DemoSession.appConfiguration == host.config); return }
        val config = host.config
        TangeAds.initialize(application,AdSdkOptions(appId = config.appId, packageName = config.packageName,
            endpointOptions = config.endpointOptions, testMode = config.testMode, userId = user.id, token = user.token,
            source = AdConfigSource.GlobalRemote()),object : AdInitStatusCallback {
            override fun onSuccess(adsEnabled: Boolean) = finishInit(true)
            override fun onNotStarted(reason: String) = finishInit(false)
            override fun onFailure(message: String) = finishInit(false)
        })
    }

    private fun logout(message: String = "") {
        DemoHotStart.enable(false)
        ready = false; releaseAds(); host.logout()
        login(message)
    }
    private fun openConfiguration() {
        cancelReturn()
        configure.launch(Intent(this,AppConfigurationActivity::class.java))
    }
    private fun home(index: Int) {
        val user = host.user ?: return
        tab = index
        page(if (index == 0) "设备列表" else "Tange 广告 SDK")
        DemoHotStart.enable(ready)
        icon("退出登录",android.R.drawable.ic_menu_revert) {
            cancelReturn()
            AlertDialog.Builder(this).setTitle("退出登录").setMessage("确定要退出当前账号吗？退出后需要重新登录。")
                .setNegativeButton("取消",null).setPositiveButton("确认退出") { _,_ -> logout() }.show()
        }
        if (index == 1) icon("应用配置",android.R.drawable.ic_menu_manage) { openConfiguration() }
        icon("第二原生广告",android.R.drawable.ic_menu_gallery,ready) { format(DemoFormat.NATIVE,"YOUR_ANDROID_NATIVE_ID") }
        icon("诊断工具",android.R.drawable.ic_menu_preferences) {
            cancelReturn(); DemoHotStart.enable(false)
            TangeDiagnostics.show(this,host.scope + mapOf("userId" to user.id,"token" to user.token)) {
                if (!isDestroyed && !isFinishing && host.user === user) home(index)
            }
        }
        if (index == 0) devices() else adPage(user)
        val tabs = row().apply { setBackgroundColor(0xffeef0fb.toInt()) }
        for ((i,name) in listOf("设备","广告演示").withIndex()) {
            val item = label(name,13,true)
            item.isSelected = index == i
            val drawable = getDrawable(if (i == 0) android.R.drawable.presence_video_online else android.R.drawable.ic_menu_slideshow)?.mutate()
            drawable?.setTint(if (i == index) primary else secondary)
            item.setCompoundDrawablesWithIntrinsicBounds(null,drawable,null,null)
            if (i == index) { item.setTypeface(null,Typeface.BOLD); item.setTextColor(primary); item.background = shape(0xffdce4ff.toInt(),26) }
            item.setOnClickListener { if (i != tab) home(i) }
            tabs.addView(item,params(0,dp(58),1f).apply { setMargins(dp(16),dp(8),dp(16),dp(8)) })
        }
        root.addView(tabs)
    }

    private fun format(type: DemoFormat, id: String = "", mode: String = "") {
        cancelReturn()
        startActivity(Intent(this,AdFormatActivity::class.java)
            .putExtra("format",type.name).putExtra("placement",id).putExtra("mode",mode))
    }
    private fun adPage(user: DemoIdentity) {
        body.addView(label(user.nickname.ifBlank { "已登录 · ID ${user.id}" }))
        body.addView(label("Flutter / Android / iOS 共用原生广告核心"))
        body.addView(label("应用配置：\n${host.config.environment.label} · App ID ${host.config.appId}\n${host.config.packageName}"))
        body.addView(label(status).apply { setTextIsSelectable(true) })
        if (ready) body.addView(label("普通页面默认开启热启；屏蔽页面退出后自动恢复",14))
        body.addView(CheckBox(this).apply {
            text = "同意初始化广告 SDK 并请求测试广告"; isChecked = true; isEnabled = false
        })
        val local = host.local
        val overseas = BuildConfig.FLAVOR == "overseas"
        val mixed = host.mixedPlacement()
        body.addView(button("初始化",true) { initialize(false) }.enabledWhen(!ready))
        body.addView(button("SDK 热启动广告 Demo") { startActivity(Intent(this,HotStartDemoActivity::class.java)) }.enabledWhen(ready))
        body.addView(button("SDK 插屏广告 Demo") { format(DemoFormat.INTERSTITIAL,"YOUR_INTERSTITIAL_ID") }.enabledWhen(ready))
        body.addView(button("激励视频演示") { format(DemoFormat.REWARD,"YOUR_ANDROID_REWARDED_ID") }.enabledWhen(ready && local && overseas))
        body.addView(button("SDK 原生全屏开屏") { format(DemoFormat.LAUNCH,"YOUR_ANDROID_NATIVE_SPLASH_ID","full") }.enabledWhen(ready && local))
        body.addView(button("SDK 默认启动页") { format(DemoFormat.LAUNCH,"YOUR_ANDROID_FLUTTER_SPLASH_ID","default") }.enabledWhen(ready && local))
        body.addView(button("自定义布局（需支持嵌入式开屏）") { format(DemoFormat.LAUNCH,"YOUR_ANDROID_CUSTOM_SPLASH_ID","custom") }.enabledWhen(ready && local))
        body.addView(button("开屏自渲染") {
            if (mixed != null) TangeAds.showLaunch(this,LaunchOptions(placementId = mixed),manual)
        }.enabledWhen(ready && mixed != null))
        if (!local) body.addView(label("请在诊断工具中开启本地配置，即可使用激励视频和开屏演示。",14))
        if (!overseas) body.addView(label("激励视频仅在海外版本提供。",14))
    }

    private fun devices() {
        val current = visit
        val total = label("0 台",14)
        val header = row().apply {
            addView(label("我的设备",22)); addView(total,params(0,-2,1f).apply { marginStart = dp(10) })
            addView(label("下拉刷新",13))
            setPadding(dp(18),0,dp(18),dp(8))
        }
        root.addView(header,1)
        body.setPadding(dp(16),dp(8),dp(16),dp(24))
        notice = label("正在加载设备…",14)
        body.addView(notice)
        val cards = column()
        val more = button("加载更多设备") {}.apply { visibility = View.GONE }
        body.addView(cards); body.addView(more)
        val slot = FrameLayout(this)
        val strip = FrameLayout(this)
        body.addView(slot,params()); root.addView(strip,params(-1,dp(60)))
        strip.visibility = if (ready) View.VISIBLE else View.GONE
        var offset = 0
        var fetching = false
        fun load(start: Int) {
            if (fetching) return
            fetching = true; more.isEnabled = false
            host.devices(start) { result ->
                if (current != visit) return@devices
                fetching = false; refresh.isRefreshing = false; more.isEnabled = true
                if (result.exceptionOrNull() is LoginExpired) { logout("登录已失效，请重新登录"); return@devices }
                val page = result.getOrNull()
                if (page == null) { notice.text = "获取设备失败，请下拉重试"; notice.visibility = View.VISIBLE; return@devices }
                if (start == 0) cards.removeAllViews()
                offset = page.next; total.text = "${page.total} 台"
                notice.text = when {
                    page.incomplete -> "部分设备信息暂未更新，下拉可重试"
                    page.total == 0 -> "暂无设备，下拉可刷新设备和广告"
                    else -> ""
                }
                notice.visibility = if (notice.text.isEmpty()) View.GONE else View.VISIBLE
                page.devices.forEach { device -> cards.addView(card(device,current)) }
                more.visibility = if (offset in (start+1) until page.total) View.VISIBLE else View.GONE
            }
        }
        fun refreshList() {
            load(0)
            if (!ready || !TangeAds.isAdsEnabled(this)) { strip.visibility = View.GONE; return }
            releaseAds()
            slot.post {
                if (visit != current || slot.width <= 0) return@post
                inline = TangeAds.showNativeAd(this,slot,null,NativeAdStyle.MEDIA_WITH_FOOTER) {}
                banner = TangeAds.showBanner(this,strip,null) { event ->
                    if (visit != current) return@showBanner
                    val height = (event["height"] as? Number)?.toInt() ?: 0
                    if (height > 0) strip.layoutParams = params(-1,dp(height))
                    if (event["stage"] == "closed") strip.visibility = View.GONE
                }
            }
        }
        more.setOnClickListener { load(offset) }
        refresh.isEnabled = true
        refresh.setOnRefreshListener { if (!ready) initialize(false) else refreshList() }
        refreshList()
    }

    private fun card(device: DeviceRow, current: Int) = column().apply {
        background = shape(Color.WHITE,16); setPadding(dp(14),dp(12),dp(14),dp(12))
        layoutParams = params().apply { bottomMargin = dp(16) }
        addView(row().apply {
            addView(label(device.name,18),params(0,-2,1f)); addView(label(device.connection,14))
        })
        addView(label(device.product + "  " + device.battery,14))
        val cover = ImageView(context).apply {
            setBackgroundColor(0xffecedf2.toInt()); scaleType = ImageView.ScaleType.CENTER_CROP
        }
        addView(cover,params(-1,dp(162)))
        cover.post { if (cover.width > 0) cover.layoutParams = params(-1,cover.width*9/16) }
        if (device.cover.startsWith("https://")) pictures.execute {
            val image = runCatching {
                val url = URL(device.cover)
                require(url.userInfo == null)
                val request = url.openConnection() as HttpURLConnection
                request.apply { connectTimeout = 8000; readTimeout = 8000; instanceFollowRedirects = false }
                try { request.inputStream.use(BitmapFactory::decodeStream) } finally { request.disconnect() }
            }.getOrNull()
            if (image != null) runOnUiThread { if (visit == current) cover.setImageBitmap(image) }
        }
        addView(label("设备 ID  " + device.id,13))
        setOnClickListener { if (tab == 0 && visit == current) detail(device) }
    }

    private fun detail(device: DeviceRow) {
        cancelReturn()
        val details = column().apply {
            setPadding(dp(24),dp(14),dp(24),dp(24))
            for ((name,value) in listOf("设备名称" to device.name,"设备 ID" to device.id,
                "设备型号" to device.product.ifBlank { "暂无型号信息" },"设备归属" to device.owner,
                "连接状态" to device.connection,"电量" to device.battery)) {
                if (value.isEmpty()) continue
                addView(label(name,17)); addView(label(value,14).apply { setTextIsSelectable(true) })
            }
        }
        val current = visit
        val dialog = android.app.Dialog(this,android.R.style.Theme_Material_Light_NoActionBar)
        deviceDialog = dialog
        val screen = column().apply {
            padSystemBars()
            setBackgroundColor(0xfff8f9ff.toInt())
            addView(label("‹  设备信息",22).apply {
                setPadding(dp(20),dp(16),dp(16),dp(16))
                setOnClickListener { dialog.dismiss() }
            })
            addView(ScrollView(context).apply { addView(details) })
        }
        dialog.setContentView(screen)
        dialog.setOnDismissListener {
            deviceDialog = null
            root.post {
                if (current == visit && !isFinishing && !isDestroyed && lifecycle.currentState.isAtLeast(androidx.lifecycle.Lifecycle.State.RESUMED))
                    interstitial?.let(TangeAds::showInterstitial)
            }
        }
        dialog.show()
        if (ready) {
            interstitial = TangeAds.createInterstitial(this,"YOUR_ANDROID_RETURN_INTERSTITIAL_ID") {}
            interstitial?.let(TangeAds::loadInterstitial)
        }
    }

    private fun cancelReturn() { interstitial?.let(TangeAds::releaseInterstitial); interstitial = null }
    private fun releaseAds() {
        cancelReturn()
        inline?.let(TangeAds::releaseNativeAd); inline = null
        banner?.let(TangeAds::releaseBanner); banner = null
    }
    override fun onPause() { inline?.setRefreshVisible(false); super.onPause() }
    override fun onResume() { super.onResume(); inline?.setRefreshVisible(true) }
    override fun onDestroy() {
        visit++
        deviceDialog?.dismiss()
        releaseAds(); host.close(); pictures.shutdownNow()
        super.onDestroy()
    }
}
