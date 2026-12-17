package com.tange.sdk.demo.startup

import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.widget.*
import androidx.lifecycle.ViewModelProvider
import com.tange.sdk.ad.launch.BaseLaunchActivity
import com.tange.sdk.ad.launch.LaunchFinishReason
import com.tange.sdk.ad.launch.LaunchResult
import com.tange.sdk.demo.BuildConfig
import com.tange.sdk.demo.MainActivity

/** The actual launcher. All splash loading, deadlines and ad cleanup come from the published SDK. */
open class DemoLaunchActivity : BaseLaunchActivity() {
    private var navigated = false
    private var preparationMessage = ""
    private var handedToSdk = false
    protected open fun startupModel(): DemoStartupViewModel = ViewModelProvider(this,
        DemoStartupViewModel.factory(application))[DemoStartupViewModel::class.java]

    override fun onLaunchCreated(savedInstanceState: Bundle?) {
        if (!isTaskRoot && intent.action == Intent.ACTION_MAIN && intent.hasCategory(Intent.CATEGORY_LAUNCHER)) {
            finish()
            return
        }
        preparationMessage = savedInstanceState?.getString("startup_message").orEmpty()
        handedToSdk = savedInstanceState?.getBoolean("startup_handed_to_sdk") == true
        // The SDK restores an already requested launch and completes it on resume.
        if (handedToSdk) return
        val model = startupModel()
        model.state.observe(this) { state ->
            if (isFinishing || isDestroyed || navigated) return@observe
            when (state) {
                StartupState.Consent -> showConsent(model)
                StartupState.Initializing -> showPreparing()
                is StartupState.Prepared -> {
                    preparationMessage = state.value.message
                    launchRoot.removeAllViews()
                    handedToSdk = true
                    val options = state.value.options
                    if (options == null) skipLaunchAd() else startLaunchAd(options)
                }
            }
        }
        model.start()
    }

    private fun panel(): LinearLayout {
        launchRoot.removeAllViews()
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            val padding = (24 * resources.displayMetrics.density).toInt()
            setPadding(padding, padding, padding, padding)
        }
        launchRoot.addView(ScrollView(this).apply {
            isFillViewport = true
            addView(column, FrameLayout.LayoutParams(-1, -2))
        }, FrameLayout.LayoutParams(-1, -1))
        column.gravity = Gravity.CENTER
        label(column, "Tange 广告 SDK", 28f)
        label(column, "启动开屏 Demo · ${BuildConfig.FLAVOR}\nSDK ${BuildConfig.VERSION_NAME}", 15f)
        return column
    }
    private fun label(column: LinearLayout, value: String, size: Float) {
        column.addView(TextView(this).apply {
            text = value; textSize = size; gravity = Gravity.CENTER
            setTextColor(0xff143d3a.toInt()); setPadding(0, 16, 0, 20)
        }, LinearLayout.LayoutParams(-1, -2))
    }
    private fun showConsent(model: DemoStartupViewModel) {
        val column = panel()
        label(column, "广告演示说明", 22f)
        label(column, "同意后将初始化当前渠道的广告 SDK，并向广告平台请求启动广告。个性化广告默认关闭。\n\n也可以暂不同意，直接浏览 Demo 页面。", 16f)
        column.addView(Button(this).apply { text = "同意并展示启动广告"; setOnClickListener { model.accept() } }, LinearLayout.LayoutParams(-1, -2))
        column.addView(Button(this).apply { text = "暂不同意，进入 Demo"; setOnClickListener { model.decline() } }, LinearLayout.LayoutParams(-1, -2))
    }
    private fun showPreparing() {
        val column = panel()
        column.addView(ProgressBar(this))
        label(column, "正在初始化广告…", 17f)
    }
    override fun onLaunchFinished(result: LaunchResult) {
        if (navigated) return
        navigated = true
        val message = if (result.reason == LaunchFinishReason.SKIPPED_BY_HOST) preparationMessage
            else "启动广告结束：${result.reason}"
        startActivity(Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(EXTRA_STARTUP_RESULT, message))
        finish()
    }
    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("startup_message", preparationMessage)
        outState.putBoolean("startup_handed_to_sdk", handedToSdk)
        super.onSaveInstanceState(outState)
    }
    companion object { const val EXTRA_STARTUP_RESULT = "demo.startup.result" }
}
