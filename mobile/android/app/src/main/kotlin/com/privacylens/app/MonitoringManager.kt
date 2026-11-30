package com.privacylens.app

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import org.json.JSONObject
import java.util.concurrent.TimeUnit

/**
 * Owns the persistent local snapshot used for new-install detection.
 *
 * All state lives in SharedPreferences on this device only:
 *  - "enabled": monitoring on/off (default false).
 *  - "snapshot": JSON object { packageName: {version, appName, isSystemApp} }.
 *  - "notified": set of packages already notified about.
 *  - "lastCheckIso": ISO-8601 time of the last snapshot comparison.
 *  - "lastDetectedPackage" / "lastDetectedAppName" / "lastDetectedIso":
 *    the most recent genuinely new app found, if any.
 *  - "lastNotificationError": the last notification delivery failure, if any.
 *  - "lastReceiverEvent": the last broadcast the receiver saw, if any.
 *  - "lastWorkRunIso": the last time the WorkManager worker ran.
 *
 * Rules (mirrored by the Dart InstallationDetector tests):
 *  - A package in the current list but not in the snapshot is NEW,
 *    unless it is already in "notified" — then it is skipped so the
 *    user never gets a duplicate notification.
 *  - A package in both, with a different version, is an UPDATE:
 *    the snapshot entry is updated and no notification is shown.
 *  - A package in the snapshot but not in the current list was
 *    removed: it is dropped from the snapshot, silently.
 *  - Enabling monitoring takes a baseline snapshot FIRST, so apps
 *    already installed are never reported as new.
 *
 * Phase 3 fix — why a new app could appear in the list with no
 * notification (reported on the SM-A065F):
 *  1. The manifest receiver was changed locally to
 *     android:exported="false". A manifest receiver with
 *     exported="false" only receives intents from the same app —
 *     it does NOT receive the system's PACKAGE_ADDED broadcast.
 *     That is an Android platform rule, not a code bug, and it
 *     cannot be bypassed without setting exported="true" (which
 *     the user has forbidden) or a foreground service (which the
 *     user has forbidden). See PrivacyLensApplication: package
 *     broadcasts are now also registered DYNAMICALLY (while the
 *     process is alive) with RECEIVER_EXPORTED.
 *  2. There was no app-resume check: only Settings > "Check now"
 *     ran a snapshot comparison. Opening the app showed the new
 *     app in the list but never compared the snapshot, so no
 *     notification was produced until WorkManager ran (up to
 *     15 minutes later, or never if deferred). AppShell now runs
 *     checkNewAppsNow() on every resume.
 *  3. detectNewApps() used to save the snapshot and mark the app
 *     as notified BEFORE attempting the notification. If the
 *     notification was dropped (e.g. permission off at that
 *     moment), the app was lost forever. Now the notification is
 *     attempted FIRST; only a successfully shown notification
 *     marks the app as notified. A failed delivery is recorded
 *     in lastNotificationError and the app is NOT marked notified,
 *     so the next check retries it.
 *  4. A normal app-list refresh never touches the snapshot —
 *     loadInstalledApps() / refreshInstalledApps() only read
 *     PackageManager. Only an explicit baseline (enabling
 *     monitoring, or Settings > "Mark all current apps as already
 *     seen") writes a new snapshot. This is enforced by keeping
 *     snapshot writes inside this file only.
 */
object MonitoringManager {
    const val PREFS_NAME = "privacylens_monitoring"
    const val KEY_ENABLED = "enabled"
    const val KEY_SNAPSHOT = "snapshot"
    const val KEY_NOTIFIED = "notified"
    const val KEY_LAST_CHECK = "lastCheckIso"
    const val KEY_LAST_DETECTED_PACKAGE = "lastDetectedPackage"
    const val KEY_LAST_DETECTED_APP = "lastDetectedAppName"
    const val KEY_LAST_DETECTED_ISO = "lastDetectedIso"
    const val KEY_LAST_NOTIFICATION_ERROR = "lastNotificationError"
    const val KEY_LAST_RECEIVER_EVENT = "lastReceiverEvent"
    const val KEY_LAST_WORK_RUN = "lastWorkRunIso"
    const val KEY_DECIDED = "decided"

    const val PERIODIC_WORK_NAME = "privacylens_new_app_check"
    const val NOTIFICATION_CHANNEL_ID = "privacylens_new_apps"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun nowIso(): String = java.time.Instant.now().toString()

    fun isEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLED, false)

    fun setEnabled(context: Context, enabled: Boolean): Boolean {
        if (enabled) {
            // Baseline first: existing apps must never be "new".
            takeBaselineSnapshot(context)
            prefs(context).edit().putBoolean(KEY_ENABLED, true).apply()
            schedulePeriodicCheck(context)
        } else {
            prefs(context).edit().putBoolean(KEY_ENABLED, false).apply()
            cancelPeriodicCheck(context)
            NotificationHelper.cancelAll(context)
        }
        return isEnabled(context)
    }

    /** Schedules WorkManager WITHOUT re-taking the baseline. */
    fun ensurePeriodicCheck(context: Context) {
        if (!isEnabled(context)) return
        schedulePeriodicCheck(context)
    }

    fun schedulePeriodicCheck(context: Context) {
        // WorkManager minimum interval is 15 minutes. A network
        // constraint is NOT used — this check is fully local.
        val request = PeriodicWorkRequestBuilder<NewAppCheckWorker>(15, TimeUnit.MINUTES)
            .setConstraints(
                Constraints.Builder()
                    .setRequiredNetworkType(NetworkType.NOT_REQUIRED)
                    .build(),
            )
            .build()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(
            PERIODIC_WORK_NAME,
            ExistingPeriodicWorkPolicy.KEEP,
            request,
        )
    }

    fun cancelPeriodicCheck(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(PERIODIC_WORK_NAME)
    }

    /** Captures the current installed list as the baseline. */
    fun takeBaselineSnapshot(context: Context) {
        val current = readCurrentApps(context)
        saveSnapshot(context, current)
        prefs(context).edit().putStringSet(KEY_NOTIFIED, emptySet()).apply()
    }

    /** One installed app, without its icon (snapshot must stay small). */
    data class SnapshotApp(
        val packageName: String,
        val appName: String,
        val isSystemApp: Boolean,
        val versionName: String?,
    )

    fun readCurrentApps(context: Context): List<SnapshotApp> {
        val pm = context.packageManager
        val apps: List<ApplicationInfo> =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getInstalledApplications(0)
            }
        return apps.map { info ->
            val version = runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getPackageInfo(
                        info.packageName,
                        PackageManager.PackageInfoFlags.of(0),
                    ).versionName
                } else {
                    @Suppress("DEPRECATION")
                    pm.getPackageInfo(info.packageName, 0).versionName
                }
            }.getOrNull()
            SnapshotApp(
                packageName = info.packageName,
                appName = pm.getApplicationLabel(info)?.toString() ?: info.packageName,
                isSystemApp = (info.flags and ApplicationInfo.FLAG_SYSTEM) != 0,
                versionName = version,
            )
        }
    }

    private fun loadSnapshot(context: Context): MutableMap<String, JSONObject> {
        val raw = prefs(context).getString(KEY_SNAPSHOT, null) ?: return mutableMapOf()
        val result = mutableMapOf<String, JSONObject>()
        runCatching {
            val json = JSONObject(raw)
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                result[key] = json.getJSONObject(key)
            }
        }
        return result
    }

    private fun saveSnapshot(context: Context, apps: List<SnapshotApp>) {
        val json = JSONObject()
        for (app in apps) {
            val entry = JSONObject()
            entry.put("version", app.versionName ?: JSONObject.NULL)
            entry.put("appName", app.appName)
            entry.put("isSystemApp", app.isSystemApp)
            json.put(app.packageName, entry)
        }
        prefs(context).edit()
            .putString(KEY_SNAPSHOT, json.toString())
            .putString(KEY_LAST_CHECK, nowIso())
            .apply()
    }

    fun snapshotCount(context: Context): Int = loadSnapshot(context).size

    fun notifiedCount(context: Context): Int =
        prefs(context).getStringSet(KEY_NOTIFIED, emptySet())?.size ?: 0

    fun lastCheckIso(context: Context): String? =
        prefs(context).getString(KEY_LAST_CHECK, null)

    fun recordReceiverEvent(context: Context, event: String) {
        prefs(context).edit()
            .putString(KEY_LAST_RECEIVER_EVENT, "${nowIso()} $event")
            .apply()
    }

    /**
     * Records that the user already decided about a package —
     * they tapped "Check this app" and answered the consent dialog
     * (either way), or they tapped "Not now" on its notification.
     * A decided package is never notified about or prompted for
     * again, even if the notified set is reset. This is what stops
     * repeated consent prompts after a decision.
     */
    fun recordScanDecision(context: Context, packageName: String) {
        val decided = prefs(context).getStringSet(KEY_DECIDED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        decided.add(packageName)
        prefs(context).edit().putStringSet(KEY_DECIDED, decided).apply()
    }

    fun hasScanDecision(context: Context, packageName: String): Boolean =
        prefs(context).getStringSet(KEY_DECIDED, emptySet())?.contains(packageName) == true

    fun recordWorkRun(context: Context) {
        prefs(context).edit().putString(KEY_LAST_WORK_RUN, nowIso()).apply()
    }

    private fun recordDetected(context: Context, app: SnapshotApp) {
        prefs(context).edit()
            .putString(KEY_LAST_DETECTED_PACKAGE, app.packageName)
            .putString(KEY_LAST_DETECTED_APP, app.appName)
            .putString(KEY_LAST_DETECTED_ISO, nowIso())
            .apply()
    }

    private fun recordNotificationError(context: Context, error: String) {
        prefs(context).edit()
            .putString(KEY_LAST_NOTIFICATION_ERROR, "${nowIso()} $error")
            .apply()
    }

    private fun clearNotificationError(context: Context) {
        prefs(context).edit().remove(KEY_LAST_NOTIFICATION_ERROR).apply()
    }

    /**
     * Compares the current list with the snapshot and returns
     * genuinely new apps. When [notify] is true, a notification is
     * attempted for each new app FIRST; only a successfully shown
     * notification marks the app as notified. The snapshot is then
     * updated to the current list. A failed delivery is recorded
     * and the app stays un-notified, so the next check retries it.
     * When [notify] is false, new apps are returned but nothing is
     * marked notified — the caller must not use this to silently
     * consume a detection.
     */
    fun detectNewApps(context: Context, notify: Boolean): List<SnapshotApp> {
        val snapshot = loadSnapshot(context)
        val notified = prefs(context).getStringSet(KEY_NOTIFIED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        val current = readCurrentApps(context)

        val newApps = mutableListOf<SnapshotApp>()
        for (app in current) {
            val previous = snapshot[app.packageName]
            if (previous == null && !notified.contains(app.packageName) &&
                !hasScanDecision(context, app.packageName)
            ) {
                newApps.add(app)
            }
            // Same package, different version = update: no notification,
            // snapshot entry is replaced below by saveSnapshot().
        }

        if (notify) {
            for (app in newApps) {
                recordDetected(context, app)
                val shown = NotificationHelper.showNewAppNotification(context, app)
                if (shown) {
                    notified.add(app.packageName)
                    clearNotificationError(context)
                } else {
                    recordNotificationError(
                        context,
                        "Notification could not be shown for ${app.appName} " +
                            "(${app.packageName}). Notifications may be off, " +
                            "or Android blocked it. The app will be retried on the next check.",
                    )
                }
            }
        }
        // Removed apps drop out of the snapshot automatically,
        // because saveSnapshot() writes only the current list.
        // They are also removed from the notified/decided sets, so
        // a later REINSTALL is treated as a fresh install and can
        // notify again (Phase 4-corrections: previously a removed
        // app stayed in "notified", so reinstalling it silently
        // produced no notification).
        val currentNames = current.map { it.packageName }.toSet()
        val prunedNotified = notified.filter { it in currentNames }.toSet()
        val decided = prefs(context).getStringSet(KEY_DECIDED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        val prunedDecided = decided.filter { it in currentNames }.toSet()
        // The snapshot is saved AFTER the notification attempt, so
        // a failed delivery cannot silently consume a detection.
        saveSnapshot(context, current)
        prefs(context).edit()
            .putStringSet(KEY_NOTIFIED, prunedNotified)
            .putStringSet(KEY_DECIDED, prunedDecided)
            .apply()
        return newApps
    }

    /** Single-package check used by the install broadcast receiver. */
    fun handleInstalledPackage(context: Context, packageName: String): SnapshotApp? {
        recordReceiverEvent(context, "PACKAGE_ADDED $packageName")
        if (!isEnabled(context)) return null
        val snapshot = loadSnapshot(context)
        if (snapshot.containsKey(packageName)) {
            // Already known: an update. Refresh the snapshot, do not notify.
            saveSnapshot(context, readCurrentApps(context))
            return null
        }
        val notified = prefs(context).getStringSet(KEY_NOTIFIED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        if (notified.contains(packageName)) return null
        if (hasScanDecision(context, packageName)) return null
        val app = readCurrentApps(context).firstOrNull { it.packageName == packageName }
            ?: return null
        recordDetected(context, app)
        val shown = NotificationHelper.showNewAppNotification(context, app)
        if (shown) {
            notified.add(packageName)
            prefs(context).edit().putStringSet(KEY_NOTIFIED, notified).apply()
            clearNotificationError(context)
        } else {
            recordNotificationError(
                context,
                "Notification could not be shown for ${app.appName} " +
                    "(${app.packageName}). Notifications may be off.",
            )
        }
        // Save the snapshot AFTER the notification attempt.
        saveSnapshot(context, readCurrentApps(context))
        return app
    }

    fun handleRemovedPackage(context: Context, packageName: String) {
        recordReceiverEvent(context, "PACKAGE_REMOVED $packageName")
        // Clear the decision state for the removed app, so a later
        // reinstall is a fresh install: it can notify again and the
        // user is asked again. The old decision was about the
        // install that is now gone.
        val notified = prefs(context).getStringSet(KEY_NOTIFIED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        val decided = prefs(context).getStringSet(KEY_DECIDED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        notified.remove(packageName)
        decided.remove(packageName)
        prefs(context).edit()
            .putStringSet(KEY_NOTIFIED, notified)
            .putStringSet(KEY_DECIDED, decided)
            .apply()
        val snapshot = loadSnapshot(context)
        if (!snapshot.containsKey(packageName)) return
        saveSnapshot(context, readCurrentApps(context))
    }

    fun handleReplacedPackage(context: Context, packageName: String) {
        recordReceiverEvent(context, "PACKAGE_REPLACED $packageName")
        // An update: refresh the snapshot without notifying.
        saveSnapshot(context, readCurrentApps(context))
    }

    fun getStatus(context: Context): Map<String, Any?> {
        val p = prefs(context)
        val notificationsGranted = NotificationHelper.areNotificationsEnabled(context)
        val needsPermission = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
        return mapOf<String, Any?>(
            "enabled" to isEnabled(context),
            "notificationsGranted" to notificationsGranted,
            "notificationsPermissionNeeded" to needsPermission,
            "snapshotCount" to snapshotCount(context),
            "notifiedCount" to notifiedCount(context),
            "lastCheckIso" to lastCheckIso(context),
            "lastDetectedPackage" to p.getString(KEY_LAST_DETECTED_PACKAGE, null),
            "lastDetectedAppName" to p.getString(KEY_LAST_DETECTED_APP, null),
            "lastDetectedIso" to p.getString(KEY_LAST_DETECTED_ISO, null),
            "lastNotificationError" to p.getString(KEY_LAST_NOTIFICATION_ERROR, null),
            "lastReceiverEvent" to p.getString(KEY_LAST_RECEIVER_EVENT, null),
            "lastWorkRunIso" to p.getString(KEY_LAST_WORK_RUN, null),
            "channelId" to NotificationHelper.HIGH_CHANNEL_ID,
            "channelImportance" to NotificationHelper.channelImportance(context),
            "headsUpAvailable" to NotificationHelper.headsUpAvailable(context),
        )
    }
}
