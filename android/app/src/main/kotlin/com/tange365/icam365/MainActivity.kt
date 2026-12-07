package com.tange365.icam365

import android.content.Context
import android.content.Intent
import android.os.Process
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.tange365.icam365/demo_push")
            .setMethodCallHandler { call, result ->
                if (call.method == "register") DemoPush.register(this, result) else result.notImplemented()
            }
        // Read-only Demo gate, matching the SDK diagnostic store. Older SDKs
        // without this setting remain disabled; never seed or apply config here.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.tange365.icam365/demo_local_ads")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isEnabled" -> result.success(localAdsEnabled())
                    "mixedSplashPlacementId" -> result.success(localMixedSplashPlacementId())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.tange365.icam365/demo_app_info")
            .setMethodCallHandler { call, result ->
                if (call.method != "getAppInfo") result.notImplemented()
                else try {
                    val info = packageManager.getPackageInfo(packageName, 0)
                    val build = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                    result.success(mapOf("version" to info.versionName.orEmpty(), "buildNumber" to build.toString()))
                } catch (_: Exception) {
                    result.error("app_info", "Unable to read installed app version", null)
                }
            }
        // Demo navigation belongs to the host, not to the advertising SDK.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.tange365.icam365/demo_navigation")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "moveToBackground" -> result.success(moveTaskToBack(true))
                    "restartApp" -> try {
                        startActivity(Intent(this, ConfigurationRestartActivity::class.java)
                            .putExtra(ConfigurationRestartActivity.EXTRA_PID, Process.myPid())
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("restart_failed", "无法重新启动应用，请手动关闭后重新打开", null)
                    }
                    else -> result.notImplemented()
                }
            }
        val vault = DemoSessionVault(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.tange365.icam365/demo_session")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "read" -> result.success(vault.read())
                        "write" -> {
                            val value = call.arguments as? String
                                ?: throw IllegalArgumentException("Session must be a string")
                            vault.write(value)
                            result.success(null)
                        }
                        "delete" -> { vault.delete(); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("session_storage", "无法访问安全登录状态，请重试", null)
                }
            }
    }

    private fun localAdsEnabled(): Boolean =
        getSharedPreferences("tange_local_ad_config", Context.MODE_PRIVATE)
            .getBoolean("useLocalAdConfig", false)

    /** Demo-only lookup; never sends the private configuration over Flutter. */
    private fun localMixedSplashPlacementId(): String? {
        if (!localAdsEnabled()) return null
        val directory = File(noBackupFilesDir, "tange-local-ad-config")
        val channel = if (BuildConfig.TANGE_ADS_CHANNEL == "overseas") "overseas" else "domestic"
        val files = listOf(File(directory, "local-ad-$channel.json")).filter(File::isFile)
        for (file in files) {
            try {
                val root = JSONObject(file.readText(Charsets.UTF_8))
                root.optString("demoMixedSplashPlacementId").trim()
                    .takeIf(String::isNotEmpty)?.let { return it }
                val platforms = root.optJSONArray("platforms") ?: continue
                for (platformIndex in 0 until platforms.length()) {
                    val platform = platforms.optJSONObject(platformIndex) ?: continue
                    if (!platform.optString("name").equals("topon", ignoreCase = true)) continue
                    val placements = platform.optJSONArray("placements") ?: continue
                    val splash = mutableListOf<String>()
                    for (placementIndex in 0 until placements.length()) {
                        val placement = placements.optJSONObject(placementIndex) ?: continue
                        if (!placement.optString("adType").equals("splash", ignoreCase = true) ||
                            placement.optInt("switch", 1) == 0) continue
                        placement.optString("adId").trim()
                            .takeIf(String::isNotEmpty)?.let(splash::add)
                    }
                    // Demo seed order is cold start, mixed splash, then other
                    // splash scenarios. An explicit root value takes priority.
                    splash.getOrNull(1)?.let { return it }
                }
            } catch (_: Exception) {
                // A corrupt local file is handled by the SDK and must not make
                // the Demo host crash or silently expose its content.
            }
        }
        return null
    }
}

/** App-owned storage: only ciphertext enters preferences; the key stays in Keystore. */
private class DemoSessionVault(context: Context) {
    private val preferences = context.getSharedPreferences("demo_session_secure_v1", Context.MODE_PRIVATE)
    private val alias = "tange_demo_session_v1"

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build())
        }.generateKey()
    }

    fun read(): String? {
        val encoded = preferences.getString("session", null) ?: return null
        val bytes = Base64.decode(encoded, Base64.NO_WRAP)
        require(bytes.size > 12)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        return String(cipher.doFinal(bytes.copyOfRange(12, bytes.size)), Charsets.UTF_8)
    }

    fun write(value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val encrypted = cipher.iv + cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        check(preferences.edit().putString("session", Base64.encodeToString(encrypted, Base64.NO_WRAP)).commit())
    }

    fun delete() {
        check(preferences.edit().remove("session").commit())
    }
}
