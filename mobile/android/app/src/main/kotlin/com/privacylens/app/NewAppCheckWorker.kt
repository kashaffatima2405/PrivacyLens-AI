package com.privacylens.app

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Periodic fallback check (WorkManager, every 15 minutes minimum).
 *
 * Runs only when monitoring is enabled. Compares the current
 * installed list with the persistent snapshot and notifies for
 * genuinely new apps. This catches installs that the broadcast
 * receiver missed — for example while the app was force-stopped
 * or the device was restarted.
 *
 * WorkManager respects Android scheduling: the check is not exact,
 * may be deferred while the device is idle or in battery saver,
 * and does not run while the app is force-stopped. That limitation
 * is disclosed in Settings.
 */
class NewAppCheckWorker(
    appContext: Context,
    params: WorkerParameters,
) : Worker(appContext, params) {
    override fun doWork(): Result {
        return try {
            if (!MonitoringManager.isEnabled(applicationContext)) {
                return Result.success()
            }
            MonitoringManager.detectNewApps(applicationContext, notify = true)
            Result.success()
        } catch (_: Exception) {
            // A failed check must not crash the worker chain; the
            // next periodic run and the on-resume check retry it.
            Result.retry()
        }
    }
}
