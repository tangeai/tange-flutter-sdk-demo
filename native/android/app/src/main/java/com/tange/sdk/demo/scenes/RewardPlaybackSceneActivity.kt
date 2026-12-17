package com.tange.sdk.demo.scenes

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.View
import android.widget.*

class RewardPlaybackSceneActivity : SceneActivity() {
    override val sceneTitle = "激励视频与回放"
    private val access = RewardAccessSession()
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var controller: RewardSceneController
    private lateinit var eventPicker: Spinner
    private lateinit var fallback: CheckBox
    private lateinit var state: TextView
    private val requestButtons = mutableListOf<Button>()
    private var requestPending = false
    private var playing = false
    private var resumed = false
    private var lastTick = 0L
    private var remainderMs = 0L
    private val eventKeys = listOf("demo-device-1|event-1|10:24:18", "demo-device-1|event-2|09:16:02")
    private val tick = object : Runnable {
        override fun run() {
            if (!resumed || !playing) return
            val now = SystemClock.elapsedRealtime()
            remainderMs += (now - lastTick).coerceAtLeast(0); lastTick = now
            while (remainderMs >= 1000 && access.seconds > 0) { access.consumeSecond(); remainderMs -= 1000 }
            if (access.seconds == 0) { playing = false; log("演示时长耗尽，暂停播放") }
            render()
            if (playing) handler.postDelayed(this, 250)
        }
    }

    override fun buildScene() {
        text("通过 TangeAds 预加载和展示，只有 onReward 回调计入奖励。广告 Activity 打开导致本页暂停时保留请求；销毁本页才取消。")
        controller = RewardSceneController(this, ::log)
        eventPicker = Spinner(this).apply {
            adapter = ArrayAdapter(this@RewardPlaybackSceneActivity, android.R.layout.simple_spinner_dropdown_item,
                listOf("片段 A · 客厅移动告警", "片段 B · 门口经过告警"))
        }
        content.addView(eventPicker)
        fallback = CheckBox(this).apply { text = "广告失败时解锁当前片段（原 App 的事件解锁策略）"; isChecked = true }
        content.addView(fallback)
        state = text("", 19f)
        eventPicker.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) = render()
            override fun onNothingSelected(parent: AdapterView<*>?) = Unit
        }
        requestButtons += button("预加载激励广告") {
            if (configured()) controller.preload()
        }
        requestButtons += button("看广告解锁选中片段") {
            if (!beginRequest()) return@button
            val event = selectedKey()
            val allowFallback = fallback.isChecked
            controller.show(onReward = {
                access.completeEvent(event, true, null, false); render()
            }) { rewarded, error ->
                access.completeEvent(event, rewarded, error, allowFallback)
                endRequest()
                log(when {
                    rewarded -> "已通过激励解锁选中片段"
                    error != null && allowFallback -> "广告失败，按事件策略解锁选中片段：$error"
                    error != null -> "广告失败，片段保持锁定：$error"
                    else -> "未收到激励，片段保持锁定"
                })
            }
        }
        requestButtons += button("看广告领取 60 秒演示时长") {
            if (!beginRequest()) return@button
            controller.show(onReward = { access.addDuration(); render() }) { rewarded, error ->
                endRequest()
                log(if (rewarded) "已增加 60 秒；重复激励回调不会重复增加" else "未获得时长：${error ?: "未完成激励"}")
            }
        }
        button("播放选中片段（本地模拟）") {
            if (requestPending) log("请等待当前广告结束")
            else if (access.isUnlocked(selectedKey())) log("正在模拟播放已解锁片段；其它片段权限不受影响")
            else log("该片段尚未解锁")
        }
        button("模拟连续回放 / 暂停（消耗演示时长）") {
            if (requestPending) { log("请等待当前广告结束"); return@button }
            if (access.seconds == 0) { log("暂无演示时长，请先完成激励"); return@button }
            playing = !playing; handler.removeCallbacks(tick)
            if (playing) { lastTick = SystemClock.elapsedRealtime(); handler.post(tick) }
            render()
        }
        text("仅演示本页内的解锁状态和时长，不修改真实账号或云存储权益。关闭广告不等于获得激励；失败解锁仅适用于片段策略，绝不增加观看时长。")
        if (SceneCatalog.placement(SceneSlot.REWARD) == null) log(SceneCatalog.unavailable(SceneSlot.REWARD))
        render()
    }
    private fun selectedKey() = eventKeys[eventPicker.selectedItemPosition.coerceAtLeast(0)]
    private fun configured(): Boolean {
        if (SceneCatalog.placement(SceneSlot.REWARD) != null) return true
        log(SceneCatalog.unavailable(SceneSlot.REWARD)); return false
    }
    private fun beginRequest(): Boolean {
        if (requestPending || !configured()) return false
        playing = false; handler.removeCallbacks(tick); requestPending = true
        requestButtons.forEach { it.isEnabled = false }; eventPicker.isEnabled = false; fallback.isEnabled = false
        render(); return true
    }
    private fun endRequest() {
        requestPending = false
        requestButtons.forEach { it.isEnabled = true }; eventPicker.isEnabled = true; fallback.isEnabled = true
        render()
    }
    private fun render() {
        if (!::state.isInitialized || isDestroyed) return
        state.text = "当前片段：${if (access.isUnlocked(selectedKey())) "已解锁" else "未解锁"}\n" +
            "演示时长：${access.seconds} 秒\n" + when { requestPending -> "等待广告完成"; playing -> "正在模拟连续回放"; else -> "播放已暂停" }
    }
    override fun onResume() {
        super.onResume(); resumed = true
        if (playing) { lastTick = SystemClock.elapsedRealtime(); handler.post(tick) }
    }
    override fun onPause() {
        resumed = false; handler.removeCallbacks(tick)
        // Ad presentation also pauses this Activity: do not cancel the reward session here.
        super.onPause()
    }
    override fun onDestroy() { handler.removeCallbacks(tick); controller.close(); super.onDestroy() }
}
