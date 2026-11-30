package com.privacylens.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * Real notifications for newly installed apps.
 *
 * Phase 4 — heads-up notifications. Physical-device testing
 * confirmed Phase 3 notifications work, but they only appear in
 * the notification panel, not immediately on the screen. The
 * cause: the Phase 2/3 channel was created with
 * IMPORTANCE_DEFAULT, and Android does not let an app raise a
 * channel's importance afterwards — createNotificationChannel()
 * silently keeps the existing channel's importance.
 *
 * Fix (the only supported one): use a NEW channel id with
 * IMPORTANCE_HIGH, and delete the old channel once. A HIGH
 * channel plus PRIORITY_HIGH makes Android show the notification
 * as a heads-up banner while the user is using the phone, where
 * Android settings permit.
 *
 * What this deliberately does NOT do:
 * - No intrusive overlays (no SYSTEM_ALERT_WINDOW).
 * - No accessibility misuse.
 * - No full-screen intent (that would take over the whole screen).
 * - If the user lowers the new channel's importance in Android
 *   Settings, the app cannot raise it back — Settings shows
 *   guidance and a button to open the channel settings instead.
 *
 * Each notification has two actions:
 *  - "Check this app" — opens MainActivity with the package name,
 *    so Flutter shows the consent dialog for that app.
 *  - "Not now" — dismisses the notification via NewAppReceiver
 *    and records the user's decision, so the app is never
 *    re-notified or re-prompted for.
 *
 * Notification IDs are derived from the package name hash so two
 * different apps never overwrite each other, and the same app is
 * never shown twice (MonitoringManager also guards duplicates).
 *
 * [showNewAppNotification] returns Boolean and never throws:
 * false means the notification was NOT shown (notifications off,
 * or Android blocked it). The caller records that failure and
 * does NOT mark the app as notified, so the next check retries it.
 */
object NotificationHelper {
    const val ACTION_SCAN_NOW = "com.privacylens.SCAN_NOW"
    const val ACTION_NOT_NOW = "com.privacylens.NOT_NOW"
    const val EXTRA_PACKAGE = "privacylens_scan_package"

    /** Old Phase 2/3 channel (IMPORTANCE_DEFAULT). Deleted once. */
    const val OLD_CHANNEL_ID = "privacylens_new_apps"

    /** Phase 4 channel (IMPORTANCE_HIGH) — heads-up banners. */
    const val HIGH_CHANNEL_ID = "privacylens_new_apps_high"

    fun areNotificationsEnabled(context: Context): Boolean {
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    /**
     * The importance of the current (HIGH) channel, or -1 when the
     * channel does not exist yet / on Android versions without
     * channels. IMPORTANCE_HIGH (4) is what makes heads-up work;
     * IMPORTANCE_DEFAULT (3) or lower means the notification only
     * appears in the panel.
     */
    fun channelImportance(context: Context): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return NotificationManager.IMPORTANCE_DEFAULT
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        return manager.getNotificationChannel(HIGH_CHANNEL_ID)?.importance
            ?: -1
    }

    /** True when a heads-up banner can actually be shown. */
    fun headsUpAvailable(context: Context): Boolean {
        if (!areNotificationsEnabled(context)) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return channelImportance(context) >= NotificationManager.IMPORTANCE_HIGH
    }

    /** Opens Android Settings for this app's notification channel. */
    fun openNotificationSettings(context: Context): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    putExtra(Settings.EXTRA_CHANNEL_ID, HIGH_CHANNEL_ID)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            } else {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.fromParts("package", context.packageName, null)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun ensureHighChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        // Migrate once from the old DEFAULT channel: its importance
        // can never be raised, so it is deleted and replaced.
        if (manager.getNotificationChannel(OLD_CHANNEL_ID) != null) {
            manager.deleteNotificationChannel(OLD_CHANNEL_ID)
        }
        if (manager.getNotificationChannel(HIGH_CHANNEL_ID) != null) {
            // Already exists. If the user lowered its importance,
            // Android will not let us raise it — that is reported
            // via channelImportance()/headsUpAvailable(), not forced.
            return
        }
        val channel = NotificationChannel(
            HIGH_CHANNEL_ID,
            "New app alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Shows a banner immediately when a new app is installed, so you can check it if you want to."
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
            ensureHighChannel(context)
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
                HIGH_CHANNEL_ID,
            )
                .setSmallIcon(R.drawable.ic_notification)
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
                // Heads-up: HIGH priority + HIGH channel importance.
                // No full-screen intent is used, by design.
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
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
