package com.tange365.icam365

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.util.Log
import com.alibaba.sdk.android.push.CloudPushService
import com.alibaba.sdk.android.push.CommonCallback
import com.alibaba.sdk.android.push.MessageReceiver
import com.alibaba.sdk.android.push.noonesdk.PushServiceFactory
import com.alibaba.sdk.android.push.notification.CPushMessage
import io.flutter.plugin.common.MethodChannel
import java.io.File

class DemoApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (!BuildConfig.DEMO_PUSH_CONFIGURED || !DemoPush.consentMarker(this).isFile) return
        val process = if (Build.VERSION.SDK_INT >= 28) getProcessName() else
            getSystemService(ActivityManager::class.java).runningAppProcesses
                ?.firstOrNull { it.pid == Process.myPid() }?.processName
        if (process == "${packageName}:channel") DemoPush.initialize(this)
    }
}

internal object DemoPush {
    private var initialized = false
    private var registered = false
    private const val permissionRequest = 4821
    private val main = Handler(Looper.getMainLooper())

    fun consentMarker(context: Context) = File(context.noBackupFilesDir, "demo-push-consent")

    fun initialize(context: Context) {
        if (initialized) return
        PushServiceFactory.init(context.applicationContext)
        PushServiceFactory.getCloudPushService().setLogLevel(CloudPushService.LOG_OFF)
        initialized = true
    }

    fun register(activity: Activity, result: MethodChannel.Result) {
        if (!BuildConfig.DEMO_PUSH_CONFIGURED) {
            result.error("not_configured", "Demo push is not configured", null)
            return
        }
        val context = activity.applicationContext
        if (Build.VERSION.SDK_INT >= 33 &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            val prefs = context.getSharedPreferences("demo_push", Context.MODE_PRIVATE)
            if (!prefs.getBoolean("permission_requested", false)) {
                prefs.edit().putBoolean("permission_requested", true).apply()
                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), permissionRequest)
            }
            result.success(null)
            return
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) { result.success(null); return }
        if (Build.VERSION.SDK_INT >= 26) {
            mapOf("1" to "默认通知", "pre54" to "设备事件", "pre61" to "用户消息",
                "pre72" to "服务消息", "message_call_bell_ring" to "呼叫").forEach { (id, name) ->
                manager.createNotificationChannel(NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH))
            }
        }
        consentMarker(context).createNewFile()
        initialize(context)
        val service = PushServiceFactory.getCloudPushService()
        fun registration(): Map<String, String>? = service.deviceId?.takeIf { it.isNotBlank() }
            ?.let { mapOf("channel" to "aliyun", "id" to it) }
        if (registered && registration() != null) { result.success(registration()); return }
        service.register(context, object : CommonCallback {
            override fun onSuccess(response: String?) { main.post {
                val value = registration()
                registered = value != null
                Log.i("DemoPush", if (registered) "registration_ok" else "registration_empty")
                result.success(value)
            } }
            override fun onFailed(code: String?, message: String?) { main.post {
                Log.w("DemoPush", "registration_failed code=" + code?.takeIf { it.matches(Regex("[A-Za-z0-9_-]{1,20}")) })
                result.error("registration_failed", "Push registration failed", null)
            } }
        })
    }
}

class DemoPushReceiver : MessageReceiver() {
    override fun onNotification(context: Context, title: String?, summary: String?, extras: Map<String, String>?) {
        Log.i("DemoPush", "notification_received")
    }
    override fun onMessage(context: Context, message: CPushMessage?) { Log.i("DemoPush", "message_received") }
    override fun onNotificationOpened(context: Context, title: String?, summary: String?, extras: String?, openType: Int) {
        // Aliyun 3.10.1: open the app (1) or an app activity (2). A URL or a
        // no-action tap must not attribute the next ordinary launch to push.
        if (openType == 1 || openType == 2) super.onNotificationOpened(context, title, summary, extras, openType)
    }
    override fun onNotificationOpened(context: Context, title: String?, summary: String?, extras: String?) {
        Log.i("DemoPush", "notification_opened")
        // Older hosted tange_ads versions lack this optional attribution API.
        val report = Runnable {
            try {
                val source = Class.forName("com.tange.sdk.ad.AppOpenSource")
                val sdk = Class.forName("com.tange.sdk.ad.TangeAdSdk")
                sdk.getMethod("reportOpenSource", Application::class.java, source)
                    .invoke(null, context.applicationContext, source.getField("pushNotification").get(null))
            } catch (_: ReflectiveOperationException) {
                Log.i("DemoPush", "open_attribution_unavailable")
            }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) report.run() else Handler(Looper.getMainLooper()).post(report)
    }
    override fun onNotificationClickedWithNoAction(context: Context, title: String?, summary: String?, extras: String?) = Unit
    override fun onNotificationRemoved(context: Context, id: String?) = Unit
    override fun onNotificationReceivedInApp(context: Context, title: String?, summary: String?,
        extras: Map<String, String>?, type: Int, activity: String?, url: String?) { Log.i("DemoPush", "notification_in_app") }
}
