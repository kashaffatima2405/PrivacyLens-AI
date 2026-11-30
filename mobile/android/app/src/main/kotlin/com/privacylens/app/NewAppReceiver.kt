package com.privacylens.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat

/**
 * Receives install / update / remove events and notification actions.
 *
 * Two registration paths exist, and they are NOT equivalent:
 *
 * 1. MANIFEST (exported="false", preserved per the user's security
 *    correction): only the internal NOT_NOW action is declared here.
 *    That action arrives as an EXPLICIT broadcast from our own
 *    PendingIntent, so exported="false" works for it.
 *    Package broadcasts (PACKAGE_ADDED etc.) are NOT declared in
 *    the manifest, because a manifest receiver with exported="false"
 *    does not receive the system's package broadcasts — the system
 *    is another app as far as that flag is concerned. Declaring
 *    them there would silently never fire, which is exactly the
 *    Phase 2 failure that was reported.
 *
 * 2. DYNAMIC (PrivacyLensApplication): while the app process is
 *    alive, NewAppReceiver is registered at runtime with
 *    RECEIVER_EXPORTED, so it DOES receive the system's package
 *    broadcasts. When the process is dead (app closed, or
 *    force-stopped), no dynamic receiver exists — the WorkManager
 *    periodic check and the app-resume snapshot comparison are
 *    the fallbacks for that case. There is no foreground service
 *    and no other persistent monitoring, by design.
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
                // The user made a decision (Not now). Record it so
                // this app is never notified about or prompted for
                // again, even if the notified set is reset.
                val pkg = intent.getStringExtra(NotificationHelper.EXTRA_PACKAGE)
                if (pkg != null) MonitoringManager.recordScanDecision(context, pkg)
                return
            }
            Intent.ACTION_PACKAGE_ADDED -> {
                if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
                val packageName = intent.data?.schemeSpecificPart ?: return
                MonitoringManager.handleInstalledPackage(context, packageName)
                AppScannerPlugin.postAppEvent("added", packageName)
            }
            Intent.ACTION_PACKAGE_REPLACED -> {
                val packageName = intent.data?.schemeSpecificPart ?: return
                MonitoringManager.handleReplacedPackage(context, packageName)
                AppScannerPlugin.postAppEvent("replaced", packageName)
            }
            Intent.ACTION_PACKAGE_REMOVED -> {
                if (intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return
                val packageName = intent.data?.schemeSpecificPart ?: return
                MonitoringManager.handleRemovedPackage(context, packageName)
                AppScannerPlugin.postAppEvent("removed", packageName)
            }
        }
    }
}
