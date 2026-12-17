package com.tange.sdk.demo.scenes

import com.tange.sdk.ad.TangeAds
import com.tg.icam.core.feat.advert.*

enum class SceneSlot(val key: String, val title: String, val space: String, val types: Set<AdType>) {
    COLD("coldStart", "冷启动", "open_screen", setOf(AdType.SPLASH)),
    HOT("hotStart", "热启动", "hot_open_screen", setOf(AdType.SPLASH, AdType.INTERSTITIAL)),
    HOME("homeInterstitial", "返回设备列表插屏", "device_list_interstitial", setOf(AdType.INTERSTITIAL)),
    DEVICE_BANNER("deviceBanner", "设备列表顶部", "device_list_banner", setOf(AdType.BANNER, AdType.NATIVE)),
    DEVICE_NATIVE("deviceNative", "设备列表信息流", "device_list_native", setOf(AdType.NATIVE)),
    PREVIEW("previewBanner", "预览页底部", "preview_banner", setOf(AdType.BANNER, AdType.NATIVE)),
    MESSAGE_BANNER("messageBanner", "消息列表顶部", "message_list_banner", setOf(AdType.BANNER, AdType.NATIVE)),
    MESSAGE_NATIVE("messageNative", "消息列表信息流", "message_list_native", setOf(AdType.NATIVE)),
    MESSAGE_DETAIL("messageDetailNative", "消息详情", "message_detail_native", setOf(AdType.NATIVE)),
    REWARD("rewardVideo", "回放激励视频", "reward_video", setOf(AdType.REWARD_VIDEO)),
}

data class ScenePlacement(val id: String, val type: AdType, val intervalMs: Long, val timeoutMs: Int)

/** Resolves logical business IDs against the installed config, never hardcodes customer IDs. */
object SceneCatalog {
    private var ids: Map<SceneSlot, String> = emptyMap()
    fun configure(defaults: Map<AdType, String>, originalScenes: Map<String, String>?) {
        ids = SceneSlot.entries.mapNotNull { slot ->
            val id = if (originalScenes != null) originalScenes[slot.key]
                else slot.types.firstNotNullOfOrNull { defaults[it] }
            id?.takeIf { it.isNotBlank() }?.let { slot to it }
        }.toMap()
    }
    fun placement(slot: SceneSlot): ScenePlacement? {
        if (!TangeAds.isInitialized()) return null
        val id = when (slot) {
            SceneSlot.COLD -> com.tange.sdk.ad.launch.LaunchOptions().placementId
            SceneSlot.HOT -> com.tange.sdk.ad.hotstart.HotStartOptions().placementId
            else -> ids[slot] ?: return null
        }
        val config = AdGlobalConfig.getInstance()
        if (!config.isAdSwitch(id)) return null
        if (slot == SceneSlot.COLD && !config.isColdStartAdEnabled()) return null
        if (slot == SceneSlot.HOT && !config.isHotStartAdEnabled()) return null
        val placement = config.getPlatformList().orEmpty().filterNotNull().flatMap { it.list.orEmpty() }
            .firstOrNull { it.adId == id && it.switch == 1 } ?: return null
        val type = AdType.fromValue(placement.adType.orEmpty()) ?: return null
        if (type !in slot.types) return null
        return ScenePlacement(id, type, (placement.showIntervalMs ?: 0).toLong().coerceAtLeast(0),
            placement.loadTimeoutMs?.takeIf { it > 0 } ?: 15000)
    }
    fun unavailable(slot: SceneSlot) = if (!TangeAds.isInitialized()) "请先返回首页初始化 SDK"
        else "${slot.title}未配置或未开启，业务页面仍可使用"
}
