package com.tange.sdk.demo

import android.app.Activity
import android.app.Application
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import com.tange.sdk.ad.TangeAdSdk
import com.tange.sdk.ad.TangeAds
import com.tange.sdk.ad.diagnostics.TangeDiagnostics
import com.tange.sdk.demo.startup.DemoPrivacy
import com.tange.services.endpoint.Endpoints
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal class DemoIdentity(val id: Int, val token: String, val nickname: String) {
    init {
        require(id > 0 && token.isNotBlank() && '\r' !in token && '\n' !in token)
    }
}

internal class DeviceRow(val id: String, val name: String, val product: String, val owner: String) {
    var connection = "状态未知"
    var cover = ""
    var battery = ""
}

internal class DevicePage(val devices: List<DeviceRow>, val total: Int, val next: Int, val incomplete: Boolean)
internal class LoginExpired : Exception()

/** App-owned HTTP and encrypted session. Passwords are never stored. */
internal class DemoHost(private val app: Application) {
    val config = DemoAppConfigurationStore(app).load()
    private val business = if (config.testMode) "https://api-test.tange365.com" else "https://api.plt.tange365.com"
    private var open = config.openApiHost
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val prefs = app.getSharedPreferences("demo_login", 0)
    private val alias = "tange.native.demo.session.v1"
    private var generation = 0
    var user: DemoIdentity? = null
        private set

    val scope get() = mapOf("environment" to config.environment.name.lowercase(),
        "appId" to config.appId, "packageName" to config.packageName,
        "openApiHost" to open, "businessApiHost" to business)
    val local get() = app.getSharedPreferences("tange_local_ad_config", 0).getBoolean("useLocalAdConfig", false)

    fun mixedPlacement(): String? = runCatching {
        if (!local) return null
        val channel = if (BuildConfig.FLAVOR == "overseas") "overseas" else "domestic"
        val root = JSONObject(File(app.noBackupFilesDir, "tange-local-ad-config/local-ad-$channel.json").readText())
        root.optString("demoMixedSplashPlacementId").trim().takeIf { it.isNotEmpty() }?.let { return it }
        val networks = root.getJSONArray("platforms")
        for (i in 0 until networks.length()) {
            val source = networks.getJSONObject(i)
            if (!source.optString("name").equals("topon", true)) continue
            val slots = source.getJSONArray("placements")
            return (0 until slots.length()).map { slots.getJSONObject(it) }
                .filter { it.optString("adType").equals("splash",true) && it.optInt("switch",1) != 0 }
                .map { it.optString("adId").trim() }.filter(String::isNotEmpty).getOrNull(1)
        }
        null
    }.getOrNull()

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias,null) as? SecretKey)?.let { return it }
        val params = KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build()
        return KeyGenerator.getInstance("AES","AndroidKeyStore").apply { init(params) }.generateKey()
    }

    private fun save(info: DemoIdentity): DemoIdentity {
        val json = JSONObject().put("id",info.id).put("token",info.token).put("nickname",info.nickname)
            .put("environment", config.environment.name).put("appId",config.appId).put("packageName",config.packageName)
        val aes = Cipher.getInstance("AES/GCM/NoPadding")
        aes.init(Cipher.ENCRYPT_MODE,key())
        val data = Base64.encodeToString(aes.iv + aes.doFinal(json.toString().toByteArray()),Base64.NO_WRAP)
        check(prefs.edit().putString("session",data).commit())
        return info
    }

    private fun read(): DemoIdentity? {
        val bytes = Base64.decode(prefs.getString("session",null) ?: return null, Base64.NO_WRAP)
        val aes = Cipher.getInstance("AES/GCM/NoPadding")
        aes.init(Cipher.DECRYPT_MODE,key(),GCMParameterSpec(128,bytes.copyOf(12)))
        val json = JSONObject(String(aes.doFinal(bytes,12,bytes.size-12)))
        if (json.getString("appId") != config.appId || json.getString("environment") != config.environment.name ||
            json.getString("packageName") != config.packageName) throw LoginExpired()
        return DemoIdentity(json.getInt("id"), json.getString("token"),json.optString("nickname"))
    }

    private fun <T> async(done: (Result<T>) -> Unit, action: () -> T) {
        if (worker.isShutdown) return
        val ticket = generation
        worker.execute {
            val result = runCatching(action)
            main.post { if (ticket == generation) done(result) }
        }
    }

    fun close() { generation++; worker.shutdownNow() }

    fun logout() {
        generation++
        user = null
        prefs.edit().remove("session").commit()
        TangeAds.updateUserInfo(app,0,"")
    }

    fun restore(done: (Result<DemoIdentity?>) -> Unit) {
        if (!DemoPrivacy.accepted(app)) return done(Result.success(null))
        fun restoreCached() = async<DemoIdentity?>({ user = it.getOrNull(); done(it) }) {
            val info = read() ?: return@async null
            val data = request("/v2/auth/token",null,info) as JSONObject
            if (data.getInt("user_id") != info.id) throw LoginExpired()
            info
        }
        TangeAds.getCachedServices(app,config.appId,config.packageName,config.endpointOptions,object : TangeAdSdk.EndpointCallback {
            override fun onSuccess(endpoints: Endpoints) {
                if (endpoints.openApi.startsWith("https://")) open = endpoints.openApi.trimEnd('/')
                restoreCached()
            }
            override fun onFailure(message: String) = restoreCached()
        })
    }

    fun login(account: String, password: String, area: String, done: (Result<DemoIdentity?>) -> Unit) {
        check(DemoPrivacy.accepted(app))
        async<DemoIdentity?>({ user = it.getOrNull(); done(it) }) {
            val fields = JSONObject().put("username",account).put("area_code",area).put("pwd",password)
            val row = request("/app/user/login",fields) as JSONObject
            save(DemoIdentity(row.getString("id").toInt(),row.getString("token"),row.optString("nickname")))
        }
    }

    fun scan(activity: Activity, done: (Result<DemoIdentity?>) -> Unit) {
        check(DemoPrivacy.accepted(app))
        val ticket = generation
        TangeDiagnostics.scan(activity) { code ->
            if (ticket != generation) return@scan
            if (code == null) done(Result.success(null))
            else TangeDiagnostics.authenticate(code,scope) { row,_ ->
                if (ticket == generation) async<DemoIdentity?>({ user = it.getOrNull(); done(it) }) {
                    requireNotNull(row)
                    save(DemoIdentity(row["userId"].toString().toInt(), row["token"] as String,""))
                }
            }
        }
    }

    fun policy(privacy: Boolean, done: (Result<Uri>) -> Unit) = async(done) {
        val url = request(if (privacy) "/app/privacy/detail/url" else "/app/protocol/detail/url",JSONObject()) as String
        val uri = Uri.parse(url)
        require(uri.scheme in listOf("http","https") && !uri.host.isNullOrBlank() && uri.userInfo == null)
        uri.buildUpon().scheme("https").build()
    }

    fun devices(offset: Int, done: (Result<DevicePage>) -> Unit) {
        val session = checkNotNull(user)
        async(done) {
            val payload = JSONObject().put("uuid","").put("device_id","").put("name","").put("offset",offset).put("limit",20)
            val page = request("/v2/device/list",payload,session) as JSONObject
            val items = page.getJSONArray("items")
            val devices = (0 until items.length()).map { i ->
                val row = items.getJSONObject(i)
                DeviceRow(row.getString("device_id"),row.optString("device_name").ifBlank { "未命名设备" },
                    row.optString("product_name"),when(row.opt("is_owner")) {
                        true -> "我的设备"; false -> "共享设备"; else -> "未知"
                    })
            }
            val ids = JSONObject().put("device_id",devices.joinToString(",") { it.id })
            var incomplete = false
            if (devices.isNotEmpty()) for (path in listOf("/v2/device/online","/v2/device/thumbnail","/v2/stats/battery")) {
                try {
                    val extras = request(path,ids,session) as JSONObject
                    for (device in devices) {
                        val extra = extras.optJSONObject(device.id) ?: continue
                        if (extra.has("is_online")) device.connection = if (extra.optBoolean("is_online")) "在线" else "离线"
                        if (extra.has("image_path")) device.cover = extra.optString("image_path")
                        val charge = extra.optInt("qoe",-1)
                        if (charge in 0..100) device.battery = "$charge%" + if (extra.optBoolean("is_charging")) " · 充电中" else ""
                    }
                } catch (expired: LoginExpired) { throw expired }
                catch (_: Exception) { incomplete = true }
            }
            DevicePage(devices,page.getInt("total"),offset+devices.size,incomplete)
        }
    }

    private fun request(path: String, fields: JSONObject?, session: DemoIdentity? = null): Any {
        val connection = URL((if (session == null) business else open)+path).openConnection() as HttpURLConnection
        val version = app.packageManager.getPackageInfo(app.packageName,0)
        val code = TangeAds.versionCode().toString()
        try {
            connection.apply {
                instanceFollowRedirects = false
                connectTimeout = 15000; readTimeout = 15000
                setRequestProperty("Accept","application/json")
                setRequestProperty("Accept-Language","zh-cn")
                setRequestProperty("X-Tg-Sdk-Version",code)
                setRequestProperty("X-Tg-App-Sdk-Version",code)
                setRequestProperty("X-Tg-App-Version",version.versionName)
                if (session != null) {
                    setRequestProperty("Authorization",session.token)
                    setRequestProperty("X-Tg-App-Id",config.appId)
                    setRequestProperty("X-Tg-App-Pkgname",config.packageName)
                    setRequestProperty("X-Tg-App-Platform","android")
                    setRequestProperty("X-Tg-Platform","android")
                } else {
                    fields?.put("appid",config.appId)?.put("pkgname",config.packageName)?.put("platform","android")
                        ?.put("version",version.versionName)?.put("version_no",BuildConfig.VERSION_CODE.toString())
                        ?.put("app_version_no",BuildConfig.VERSION_CODE.toString())?.put("appstore","default")
                        ?.put("country_code","CN")?.put("language","zh-cn")
                }
                if (fields != null) {
                    requestMethod = "POST"; doOutput = true
                    setRequestProperty("Content-Type","application/json; charset=utf-8")
                    outputStream.use { it.write(fields.toString().toByteArray()) }
                }
            }
            if (connection.responseCode == 401 && session != null) throw LoginExpired()
            check(connection.responseCode == 200)
            val json = JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
            if (session != null && json.optInt("code") == 401) throw LoginExpired()
            check(json.optInt("ok") == 1 && (session == null || json.optInt("code") == 200))
            return json.get("data")
        } finally { connection.disconnect() }
    }
}
