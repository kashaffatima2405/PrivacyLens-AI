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
 *  - "snapshot": JSON object { packageName: {version, firstInstall} }.
 *  - "notified": set of packages already notified about.
 *  - "lastCheckIso": ISO-8601 time of the last snapshot comparison.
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
 */
object MonitoringManager {
    const val PREFS_NAME = "privacylens_monitoring"
    const val KEY_ENABLED = "enabled"
    const val KEY_SNAPSHOT = "snapshot"
    const val KEY_NOTIFIED = "notified"
    const val KEY_LAST_CHECK = "lastCheckIso"

    const val PERIODIC_WORK_NAME = "privacylens_new_app_check"
    const val NOTIFICATION_CHANNEL_ID = "privacylens_new_apps"

    fun isEnabled(context: Context): Boolean {
        return context
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_ENABLED, false)
    }

    fun setEnabled(context: Context, enabled: Boolean): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (enabled) {
            // Baseline first: existing apps must never be "new".
            takeBaselineSnapshot(context)
            prefs.edit().putBoolean(KEY_ENABLED, true).apply()
            schedulePeriodicCheck(context)
        } else {
            prefs.edit().putBoolean(KEY_ENABLED, false).apply()
            cancelPeriodicCheck(context)
            NotificationHelper.cancelAll(context)
        }
        return isEnabled(context)
    }

    fun schedulePeriodicCheck(context: Context) {
        // WorkManager minimum interval is 15 minutes. A network
        // constraint is NOT used — this check is fully local.
        // No charging / idle constraints: the check is cheap and
        // should run even on battery.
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
        // A fresh baseline means nothing is "already notified" any more.
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putStringSet(KEY_NOTIFIED, emptySet())
            .apply()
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
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_SNAPSHOT, null) ?: return mutableMapOf()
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
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, json.toString())
            .putString(KEY_LAST_CHECK, java.time.Instant.now().toString())
            .apply()
    }

    fun snapshotCount(context: Context): Int = loadSnapshot(context).size

    fun notifiedCount(context: Context): Int {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getStringSet(KEY_NOTIFIED, emptySet())
            ?.size ?: 0
    }

    fun lastCheckIso(context: Context): String? {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_LAST_CHECK, null)
    }

    /**
     * Compares the current list with the snapshot, updates the
     * snapshot to the current list, and returns genuinely new apps.
     * Notifications are shown here by the caller when [notify] is
     * true; the worker and the receiver both use this one path so
     * duplicate prevention cannot drift between them.
     */
    fun detectNewApps(context: Context, notify: Boolean): List<SnapshotApp> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val snapshot = loadSnapshot(context)
        val notified = prefs.getStringSet(KEY_NOTIFIED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        val current = readCurrentApps(context)

        val newApps = mutableListOf<SnapshotApp>()
        for (app in current) {
            val previous = snapshot[app.packageName]
            if (previous == null) {
                if (!notified.contains(app.packageName)) {
                    newApps.add(app)
                    notified.add(app.packageName)
                }
            }
            // Same package, different version = update: no notification,
            // snapshot entry is replaced below by saveSnapshot().
        }
        // Removed apps drop out of the snapshot automatically.
        saveSnapshot(context, current)
        prefs.edit().putStringSet(KEY_NOTIFIED, notified).apply()

        if (notify) {
            for (app in newApps) {
                NotificationHelper.showNewAppNotification(context, app)
            }
        }
        // Removed apps drop out of the snapshot automatically,
        // because saveSnapshot() above wrote only the current list.
        return newApps
    }

    /** Single-package check used by the install broadcast receiver. */
    fun handleInstalledPackage(context: Context, packageName: String): SnapshotApp? {
        if (!isEnabled(context)) return null
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val snapshot = loadSnapshot(context)
        if (snapshot.containsKey(packageName)) {
            // Already known: an update (or a re-install of a known
            // package). Refresh the snapshot, do not notify.
            val current = readCurrentApps(context)
            saveSnapshot(context, current)
            return null
        }
        val notified = prefs.getStringSet(KEY_NOTIFIED, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        if (notified.contains(packageName)) return null
        val app = readCurrentApps(context).firstOrNull { it.packageName == packageName }
            ?: return null
        notified.add(packageName)
        prefs.edit().putStringSet(KEY_NOTIFIED, notified).apply()
        saveSnapshot(context, readCurrentApps(context))
        NotificationHelper.showNewAppNotification(context, app)
        return app
    }

    fun handleRemovedPackage(context: Context, packageName: String) {
        val snapshot = loadSnapshot(context)
        if (!snapshot.containsKey(packageName)) return
        val current = readCurrentApps(context)
        saveSnapshot(context, current)
    }

    fun getStatus(context: Context): Map<String, Any?> {
        val notificationsGranted = NotificationHelper.areNotificationsEnabled(context)
        val needsPermission = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
        return mapOf<String, Any?>(
            "enabled" to isEnabled(context),
            "notificationsGranted" to notificationsGranted,
            "notificationsPermissionNeeded" to needsPermission,
            "snapshotCount" to snapshotCount(context),
            "notifiedCount" to notifiedCount(context),
            "lastCheckIso" to lastCheckIso(context),
        )
    }
}
