package com.tange.sdk.demo

import android.content.Context
import android.content.SharedPreferences

/** Demo-only presets, matching the reference application's application configuration. */
enum class DemoApiEnvironment(val label: String, val defaultAppId: String, val openApiHost: String) {
    TEST("测试环境", "1553153", "https://openapi-test.tange365.com"),
    PRODUCTION("正式环境", "YOUR_PRODUCTION_APP_ID", "https://openapi-cn01.tange365.com");

    fun presetAppId(context: Context): String {
        if (this == TEST) return defaultAppId
        return runCatching {
            context.assets.open("demo-production-id.txt").bufferedReader().use { it.readText().trim() }
                .takeIf { it.isNotEmpty() && it.all(Char::isDigit) }
        }.getOrNull() ?: defaultAppId
    }

    companion object {
        fun fromSaved(value: String?) = entries.firstOrNull { it.name == value } ?: TEST
    }
}

data class DemoAppConfiguration(
    val environment: DemoApiEnvironment = DemoApiEnvironment.TEST,
    val appId: String = environment.defaultAppId,
    // Request identity only; editing this does not change the installed applicationId.
    val packageName: String = DEFAULT_PACKAGE_NAME,
) {
    val endpointOptions get() = com.tange.services.endpoint.EndpointOptions(
        environment = if (environment == DemoApiEnvironment.PRODUCTION)
            com.tange.services.endpoint.ServiceEnvironment.PRODUCTION else com.tange.services.endpoint.ServiceEnvironment.TEST)
    val openApiHost get() = environment.openApiHost
    val testMode get() = environment == DemoApiEnvironment.TEST
    val summary get() = "${environment.label} · App ID $appId\n$packageName\n$openApiHost"

    fun normalized(): DemoAppConfiguration {
        val value = copy(appId = appId.trim(), packageName = packageName.trim())
        require(value.appId.isNotEmpty() && value.packageName.isNotEmpty()) { "App ID 和包名不能为空" }
        return value
    }

    companion object {
        const val DEFAULT_PACKAGE_NAME = "com.tange365.icam365"

        fun fromSaved(environment: String?, appId: String?, packageName: String?): DemoAppConfiguration {
            val selected = DemoApiEnvironment.fromSaved(environment)
            return DemoAppConfiguration(selected,
                appId?.trim()?.takeIf(String::isNotEmpty) ?: selected.defaultAppId,
                packageName?.trim()?.takeIf(String::isNotEmpty) ?: DEFAULT_PACKAGE_NAME)
        }
    }
}

class DemoAppConfigurationStore(private val preferences: SharedPreferences) {
    constructor(context: Context) : this(context.getSharedPreferences("demo_app_configuration", Context.MODE_PRIVATE))

    fun load() = DemoAppConfiguration.fromSaved(preferences.getString("environment", null),
        preferences.getString("app_id", null), preferences.getString("package_name", null))

    fun save(configuration: DemoAppConfiguration) {
        val value = configuration.normalized()
        // One editor transaction keeps environment and request identity together.
        check(preferences.edit().putString("environment", value.environment.name)
            .putString("app_id", value.appId).putString("package_name", value.packageName).commit()) {
            "配置保存失败，请重试"
        }
    }
}
