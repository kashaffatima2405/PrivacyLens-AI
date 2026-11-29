package com.privacylens.app

import android.app.Application
import android.content.Intent
import android.content.IntentFilter
import android.os.Build

/**
 * Application class. Two jobs, both local:
 *
 * 1. Register the package broadcast receiver DYNAMICALLY, while
 *    the process is alive. A manifest receiver with
 *    exported="false" cannot receive the system's PACKAGE_ADDED
 *    broadcast, so the dynamic registration is the only way to get
 *    an immediate install event under the user's exported="false"
 *    correction. Registration uses RECEIVER_EXPORTED on API 33+
 *    (required to receive broadcasts from the system); on older
 *    APIs the plain registerReceiver() overload is used.
 *    When the process dies (app closed, force-stopped), this
 *    receiver is gone — WorkManager and the app-resume snapshot
 *    comparison are the fallbacks. No foreground service is used.
 *
 * 2. Re-schedule the WorkManager periodic check if monitoring is
 *    enabled, WITHOUT re-taking the baseline snapshot. This covers
 *    the case where WorkManager work was lost (app update, reboot)
 *    while monitoring was on.
 */
class PrivacyLensApplication : Application() {

    private val packageReceiver = NewAppReceiver()

    override fun onCreate() {
        super.onCreate()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REPLACED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addDataScheme("package")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(packageReceiver, filter, RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(packageReceiver, filter)
        }
        MonitoringManager.ensurePeriodicCheck(this)
    }
}
