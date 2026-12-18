package com.tange.sdk.demo.scenes

import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.RelativeLayout
import android.widget.TextView
import android.widget.Toast
import com.tange.sdk.ad.launch.BaseLaunchActivity
import com.tange.sdk.ad.launch.LaunchOptions
import com.tange.sdk.ad.launch.LaunchResult
import com.tange.sdk.demo.R

/** Customer-facing example: only theme, placement selection and host navigation remain here. */
class SdkLaunchDemoActivity : BaseLaunchActivity() {
    override fun onLaunchCreated(savedInstanceState: Bundle?) {
        val placement = intent.getStringExtra("demoPlacement")
        if (!placement.isNullOrBlank()) {
            val density = resources.displayMetrics.density
            val palette = intArrayOf(0xfff4faff.toInt(),0xffffffff.toInt(),0xff212634.toInt())
            val color = intent.getIntExtra("background",0).coerceIn(0,2)
            setLaunchBackgroundColor(palette[color])
            val visible = intent.getBooleanExtra("visible",true)
            val padding = (intent.getIntExtra("padding",0)*density).toInt()
            val brandHeight = if (visible) (intent.getIntExtra("height",72)*density).toInt()
                .coerceAtMost((resources.displayMetrics.heightPixels*.2f).toInt()-2*padding).coerceAtLeast(0) else 0
            val top = intent.getBooleanExtra("top",false)
            val container = launchRoot.layoutParams as android.view.ViewGroup.MarginLayoutParams
            container.setMargins(padding,padding + if (top) brandHeight else 0,
                padding,padding + if (top) 0 else brandHeight)
            launchRoot.layoutParams = container
            if (visible) {
                val title = TextView(this).apply {
                    text = intent.getStringExtra("brand"); textSize = 20f
                    gravity = Gravity.CENTER
                    setTextColor(if (color == 2) 0xffffffff.toInt() else 0xff1a1b21.toInt())
                    if (intent.getBooleanExtra("logo",true))
                        setCompoundDrawables(null,getDrawable(R.drawable.icam365_logo)?.apply {
                            val edge = (30*density).toInt().coerceAtMost(brandHeight / 2)
                            setBounds(0,0,edge,edge)
                        },null,null)
                }
                val parent = launchRoot.parent as RelativeLayout
                parent.addView(title, RelativeLayout.LayoutParams(-1,brandHeight).apply {
                    addRule(if (top) RelativeLayout.ALIGN_PARENT_TOP else RelativeLayout.ALIGN_PARENT_BOTTOM)
                })
            }
            startLaunchAd(LaunchOptions(placementId = placement))
            return
        }
        if (intent.getBooleanExtra("auto_start", false)) {
            beginColdStart()
            return
        }
        if (savedInstanceState?.getBoolean("code_background") == true) useCodeBackground()
        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            val padding = (24 * resources.displayMetrics.density).toInt()
            setPadding(padding, padding, padding, padding)
        }
        fun text(value: String, size: Float) = controls.addView(TextView(this).apply {
            text = value; textSize = size; gravity = Gravity.CENTER
            setTextColor(0xff143d3a.toInt()); setPadding(0, 12, 0, 20)
        })
        fun button(value: String, action: () -> Unit) = controls.addView(Button(this).apply {
            text = value; setOnClickListener { action() }
        }, LinearLayout.LayoutParams(-1, -2))
        text("SDK 启动页", 28f)
        text("页面与开屏流程来自 SDK\n背景由宿主主题或代码设置", 17f)
        button("恢复 XML 渐变背景") {
            codeBackground = false
            setLaunchBackgroundResource(R.drawable.demo_launch_background)
        }
        button("切换代码纯色背景") { useCodeBackground() }
        button("加载开屏并进入设备列表") { beginColdStart() }
        button("不展示广告，进入设备列表") { skipLaunchAd() }
        button("返回场景页") { finish() }
        text("实际广告需先在首页完成 SDK 初始化；无配置、失败或超时仍会继续进入设备列表。", 14f)
        launchRoot.addView(controls, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER))
    }

    private var codeBackground = false
    private fun useCodeBackground() {
        codeBackground = true
        setLaunchBackgroundColor(0xffffead1.toInt())
    }
    private fun beginColdStart() {
        launchRoot.removeAllViews()
        val placement = SceneCatalog.placement(SceneSlot.COLD)
        if (placement == null) skipLaunchAd()
        else startLaunchAd(LaunchOptions(loadTimeoutMs = placement.timeoutMs))
    }
    override fun onLaunchFinished(result: LaunchResult) {
        if (intent.hasExtra("demoPlacement")) {
            setResult(RESULT_OK,Intent().putExtra("reason",result.reason.name))
            finish()
            return
        }
        Toast.makeText(this, "启动完成：${result.reason}", Toast.LENGTH_SHORT).show()
        startActivity(Intent(this, DeviceSceneActivity::class.java))
        finish()
    }
    override fun onSaveInstanceState(outState: Bundle) {
        outState.putBoolean("code_background", codeBackground)
        super.onSaveInstanceState(outState)
    }
}
