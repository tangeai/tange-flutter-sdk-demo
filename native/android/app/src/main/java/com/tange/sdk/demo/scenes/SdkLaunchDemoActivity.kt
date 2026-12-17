package com.tange.sdk.demo.scenes

import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import com.tange.sdk.ad.launch.BaseLaunchActivity
import com.tange.sdk.ad.launch.LaunchOptions
import com.tange.sdk.ad.launch.LaunchResult
import com.tange.sdk.demo.R

/** Customer-facing example: only theme, placement selection and host navigation remain here. */
class SdkLaunchDemoActivity : BaseLaunchActivity() {
    override fun onLaunchCreated(savedInstanceState: Bundle?) {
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
        Toast.makeText(this, "启动完成：${result.reason}", Toast.LENGTH_SHORT).show()
        startActivity(Intent(this, DeviceSceneActivity::class.java))
        finish()
    }
    override fun onSaveInstanceState(outState: Bundle) {
        outState.putBoolean("code_background", codeBackground)
        super.onSaveInstanceState(outState)
    }
}
