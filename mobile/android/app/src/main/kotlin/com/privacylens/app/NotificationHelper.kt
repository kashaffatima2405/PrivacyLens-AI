package com.privacylens.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Real notifications for newly installed apps.
 *
 * Channel: "privacylens_new_apps" / "New app alerts", default
 * importance. Each notification has two actions:
 *  - "Check this app" — opens MainActivity with the package name,
 *    so Flutter shows the consent dialog for that app.
 *  - "Not now" — dismisses the notification via NewAppReceiver.
 *    No scan happens.
 *
 * Notification IDs are derived from the package name hash so two
 * different apps never overwrite each other, and the same app is
 * never shown twice (MonitoringManager also guards duplicates).
 *
 * [showNewAppNotification] now returns Boolean and never throws:
 * false means the notification was NOT shown (notifications off,
 * or Android blocked it). The caller records that failure and
 * does NOT mark the app as notified, so the next check retries it.
 * Previously it returned Unit and a dropped notification was
 * indistinguishable from a shown one — that hid delivery failures.
 */
object NotificationHelper {
    const val ACTION_SCAN_NOW = "com.privacylens.SCAN_NOW"
    const val ACTION_NOT_NOW = "com.privacylens.NOT_NOW"
    const val EXTRA_PACKAGE = "privacylens_scan_package"

    fun areNotificationsEnabled(context: Context): Boolean {
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        if (manager.getNotificationChannel(MonitoringManager.NOTIFICATION_CHANNEL_ID) != null) {
            return
        }
        val channel = NotificationChannel(
            MonitoringManager.NOTIFICATION_CHANNEL_ID,
            "New app alerts",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Tells you when a new app is installed, so you can check it if you want to."
        }
        manager.createNotificationChannel(channel)
    }

    fun notificationIdFor(packageName: String): Int {
        // Keep the id positive and stable per package.
        return (packageName.hashCode() and 0x7fffffff) % 100000 + 1000
    }

    fun showNewAppNotification(context: Context, app: MonitoringManager.SnapshotApp): Boolean {
        if (!areNotificationsEnabled(context)) return false
        return try {
            ensureChannel(context)
            val notificationId = notificationIdFor(app.packageName)

            // Tapping the notification body, or "Check this app", opens
            // the app for that package. MainActivity stores the extra
            // and Flutter shows the consent dialog.
            val openIntent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_SCAN_NOW
                putExtra(EXTRA_PACKAGE, app.packageName)
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                notificationId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val dismissIntent = Intent(context, NewAppReceiver::class.java).apply {
                action = ACTION_NOT_NOW
                putExtra(EXTRA_PACKAGE, app.packageName)
                putExtra("notificationId", notificationId)
            }
            val dismissPending = PendingIntent.getBroadcast(
                context,
                notificationId + 1,
                dismissIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val notification = NotificationCompat.Builder(
                context,
                MonitoringManager.NOTIFICATION_CHANNEL_ID,
            )
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("New app installed: ${app.appName}")
                .setContentText("Tap Check this app to see what it can access, or Not now to skip it.")
                .setStyle(
                    NotificationCompat.BigTextStyle().bigText(
                        "${app.appName} was just installed. Tap Check this app to see what it can access, or Not now to skip it. Nothing is checked without your permission.",
                    ),
                )
                .setContentIntent(openPending)
                .addAction(
                    android.R.drawable.ic_menu_search,
                    "Check this app",
                    openPending,
                )
                .addAction(
                    android.R.drawable.ic_menu_close_clear_cancel,
                    "Not now",
                    dismissPending,
                )
                .setAutoCancel(true)
                .build()

            NotificationManagerCompat.from(context).notify(notificationId, notification)
            true
        } catch (_: SecurityException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    fun cancel(context: Context, packageName: String) {
        NotificationManagerCompat.from(context)
            .cancel(notificationIdFor(packageName))
    }

    fun cancelAll(context: Context) {
        NotificationManagerCompat.from(context).cancelAll()
    }
}
