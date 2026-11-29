package com.privacylens.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat

/**
 * Receives install / update / remove events and notification actions.
 *
 * - ACTION_PACKAGE_ADDED (and not replacing): a genuinely new app.
 *   Only notifies when monitoring is enabled; the snapshot check
 *   in MonitoringManager prevents duplicates and update noise.
 * - ACTION_PACKAGE_REPLACED: an update. Snapshot is refreshed,
 *   no notification.
 * - ACTION_PACKAGE_REMOVED (and not replacing): snapshot entry
 *   is dropped, silently.
 * - ACTION_NOT_NOW: the user dismissed a new-app notification.
 *   The notification is cancelled and no scan happens.
 *
 * Limitation, disclosed in the app: if PrivacyLens is force-stopped,
 * Android does not deliver these broadcasts until the app is opened
 * again. The periodic WorkManager check and the on-resume snapshot
 * comparison are the fallbacks for that case.
 */
class NewAppReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            NotificationHelper.ACTION_NOT_NOW -> {
                val notificationId = intent.getIntExtra("notificationId", -1)
                if (notificationId != -1) {
                    NotificationManagerCompat.from(context).cancel(notificationId)
                } else {
                    val pkg = intent.getStringExtra(NotificationHelper.EXTRA_PACKAGE)
                    if (pkg != null) NotificationHelper.cancel(context, pkg)
                }
                return
            }
            Intent.ACTION_PACKAGE_ADDED -> {
                if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
                val packageName = intent.data?.schemeSpecificPart ?: return
                MonitoringManager.handleInstalledPackage(context, packageName)
            }
            Intent.ACTION_PACKAGE_REPLACED -> {
                val packageName = intent.data?.schemeSpecificPart ?: return
                // Update: refresh the snapshot without notifying.
                MonitoringManager.handleInstalledPackage(context, packageName)
            }
            Intent.ACTION_PACKAGE_REMOVED -> {
                if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
                val packageName = intent.data?.schemeSpecificPart ?: return
                MonitoringManager.handleRemovedPackage(context, packageName)
            }
        }
    }
}
