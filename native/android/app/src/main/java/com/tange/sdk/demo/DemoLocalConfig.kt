package com.tange.sdk.demo

import android.content.Context
import com.google.gson.Gson
import com.tange.sdk.ad.AdConfiguration
import com.tg.icam.core.feat.advert.AdType
import com.tg.icam.core.feat.advert.TGADConfigEntity
import com.tg.icam.core.feat.advert.TGAdBean

/** Local, flavor-specific presets supplied by the host Demo; not part of the published SDK. */
data class DemoLocalConfig(
    val label: String,
    val sdkAppId: String,
    val global: TGADConfigEntity,
    val demoPlacements: Map<String, String>,
    val scenePlacements: Map<String, String>? = null,
) {
    fun placements(type: AdType) = global.list.orEmpty().flatMap { it.list.orEmpty() }
        .filter { it.adType == type.value && it.switch == 1 }

    fun configuration(): AdConfiguration {
        // The original overseas preset uses 0 for some load timeouts. The standalone
        // API requires a positive timeout; apply the Demo's 15 s default to a copy.
        val runtimeGlobal = global.copy(list = global.list.orEmpty().map { platform ->
            platform.copy(list = platform.list.orEmpty().map { placement ->
                placement.copy(loadTimeoutMs = placement.loadTimeoutMs?.takeIf { it > 0 } ?: 15000)
            })
        })
        val enabled = runtimeGlobal.list.orEmpty().flatMap { it.list.orEmpty() }
            .filter { it.switch == 1 }.mapNotNull { it.adId }.distinct()
        return AdConfiguration(runtimeGlobal, TGAdBean(list = enabled))
    }

    companion object {
        fun load(context: Context, platform: String): DemoLocalConfig? {
            val file = "$platform.json"
            if (file !in context.assets.list("").orEmpty()) return null
            return context.assets.open(file).bufferedReader().use { Gson().fromJson(it, DemoLocalConfig::class.java) }
        }
    }
}
