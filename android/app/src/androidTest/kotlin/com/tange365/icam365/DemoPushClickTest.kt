package com.tange365.icam365

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import androidx.test.platform.app.InstrumentationRegistry
import com.aliyun.ams.emas.push.AgooMessageReceiver
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/** A same-app notification exercises the installed receiver independently of the cloud sender. */
class DemoPushClickTest {
    @Test fun notificationActionReachesAliyunOpenCallback() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val manager = context.getSystemService(NotificationManager::class.java)
        assumeTrue(Build.VERSION.SDK_INT >= 26 && manager.areNotificationsEnabled())
        val title = "Demo push click"
        val click = Intent(context, DemoPushReceiver::class.java)
            .setAction(AgooMessageReceiver.NOTIFICATION_OPENED_ACTION)
            .putExtra(AgooMessageReceiver.TITLE, title)
            .putExtra(AgooMessageReceiver.EXTRA_MAP, "{}")
        val since = System.currentTimeMillis() / 1000
        val channel = "demo_push_instrumentation"
        manager.createNotificationChannel(NotificationChannel(channel, "Push test", NotificationManager.IMPORTANCE_DEFAULT))
        try {
            manager.notify(4591, Notification.Builder(context, channel)
                .setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle(title)
                .setContentText("Local receiver test").setAutoCancel(true)
                .setContentIntent(PendingIntent.getBroadcast(context, 4591, click,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)).build())
            assertTrue("System did not publish the fixture", waitUntil(5000) {
                manager.activeNotifications.any { it.id == 4591 }
            })
            if (InstrumentationRegistry.getArguments().getString("waitForSystemTap") == "true") {
                assertTrue("Tap the Demo push click notification", waitUntil(45000) {
                    manager.activeNotifications.none { it.id == 4591 }
                })
            } else {
                manager.activeNotifications.first { it.id == 4591 }.notification.contentIntent.send()
            }
            assertTrue("Installed receiver did not receive open", waitUntil(5000) {
                val pipe = instrumentation.uiAutomation.executeShellCommand("logcat -d -v epoch -s DemoPush:I")
                ParcelFileDescriptor.AutoCloseInputStream(pipe).bufferedReader().useLines { lines ->
                    lines.any { (it.trimStart().substringBefore(' ').toDoubleOrNull() ?: 0.0) >= since &&
                        it.endsWith("notification_opened") }
                }
            })
        } finally {
            manager.cancel(4591)
            manager.deleteNotificationChannel(channel)
        }
    }

    private fun waitUntil(timeoutMs: Long, check: () -> Boolean): Boolean {
        val until = SystemClock.elapsedRealtime() + timeoutMs
        do {
            if (check()) return true
            SystemClock.sleep(200)
        } while (SystemClock.elapsedRealtime() < until)
        return false
    }
}
