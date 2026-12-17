package com.tange.sdk.demo.scenes

import android.content.Intent
import android.widget.TextView
import com.tange.sdk.demo.hotstart.HotStartDemoActivity

class StartupSceneActivity : SceneActivity() {
    override val sceneTitle = "冷启动 / 热启动"
    private lateinit var state: TextView
    override fun buildScene() {
        text("冷启动：加载完成后展示，关闭、跳过、失败或超时后只进入首页一次。热启动：返回时按配置决定使用开屏还是插屏，并检查展示间隔。")
        state = text("等待启动流程", 19f)
        button("开始冷启动流程") {
            startActivity(Intent(this, SdkLaunchDemoActivity::class.java).putExtra("auto_start", true))
            finish()
        }
        button("SDK 启动页与背景设置") { open(SdkLaunchDemoActivity::class.java) }
        button("SDK 全局热启动与页面过滤") { open(HotStartDemoActivity::class.java) }
        button("直接进入设备列表") { open(DeviceSceneActivity::class.java); finish() }
    }
}
