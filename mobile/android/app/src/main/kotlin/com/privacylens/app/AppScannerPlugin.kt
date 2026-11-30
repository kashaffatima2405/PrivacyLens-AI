package com.privacylens.app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.PermissionInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.ByteArrayOutputStream

/**
 * Native bridge for Phase 1 + Phase 2.
 *
 * All data comes from Android PackageManager. Nothing is hardcoded,
 * no app list is invented, and no permission state is guessed.
 *
 * Performance (Part B) — the Phase 1 cause of skipped frames:
 * getInstalledApps() used to encode a 96 px PNG for all 422 apps
 * in one channel call (~5 MB at once). Now:
 *  - getInstalledApps(includeIcons=false by default) returns
 *    metadata only — no icon decoding on the main path.
 *  - getAppIcon(packageName) loads ONE icon, on a background
 *    thread, only when its row becomes visible. Dart caches it.
 *  - All PackageManager work runs on a background thread; results
 *    are posted to the main thread. Nothing here suppresses logs.
 *
 * Package visibility (Android 11+, API 30+):
 * getInstalledApplications() returns only apps visible to this app.
 * With QUERY_ALL_PACKAGES the full list is visible. Without it,
 * the <queries> launcher intent still makes launcher apps visible.
 * See docs/LIMITATIONS.md. The Flutter UI discloses this.
 */
class AppScannerPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var eventChannel: EventChannel? = null

    companion object {
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1001

        // EventChannel sink for install/remove events, set by Dart
        // when it starts listening. The dynamic receiver posts here
        // so the Flutter app list can refresh immediately, without
        // polling. Null when nobody is listening — events are then
        // simply not delivered (the resume check is the fallback).
        @Volatile
        private var eventSink: EventChannel.EventSink? = null

        /** Called by NewAppReceiver on the main thread's receiver path. */
        fun postAppEvent(action: String, packageName: String) {
            val sink = eventSink ?: return
            Handler(Looper.getMainLooper()).post {
                runCatching {
                    sink.success(
                        mapOf<String, Any?>(
                            "action" to action,
                            "packageName" to packageName,
                        ),
                    )
                }
            }
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.privacylens/app_scanner")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "com.privacylens/app_events")
        eventChannel?.setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            },
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        eventSink = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != NOTIFICATION_PERMISSION_REQUEST_CODE) return false
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getInstalledApps" -> {
                val includeIcons = call.argument<Boolean>("includeIcons") ?: false
                runInBackground(result) { getInstalledApps(includeIcons) }
            }
            "getAppPermissions" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "packageName is required.", null)
                } else {
                    runInBackground(result) { getAppPermissions(packageName) }
                }
            }
            "getDeviceInfo" -> runInBackground(result) { getDeviceInfo() }
            "getAppIcon" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "packageName is required.", null)
                } else {
                    runInBackground(result) { getAppIcon(packageName) }
                }
            }
            "openAppSettings" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "packageName is required.", null)
                } else {
                    result.success(openAppSettings(packageName))
                }
            }
            "getPendingScanPackage" -> {
                result.success(MainActivity.takePendingScanPackage())
            }
            "isMonitoringEnabled" -> {
                result.success(MonitoringManager.isEnabled(context))
            }
            "setMonitoringEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                runInBackground(result) {
                    MonitoringManager.setEnabled(context, enabled)
                }
            }
            "getMonitoringStatus" -> {
                runInBackground(result) { MonitoringManager.getStatus(context) }
            }
            "requestNotificationPermission" -> {
                requestNotificationPermission(result)
            }
            "checkNewAppsNow" -> {
                runInBackground(result) {
                    if (!MonitoringManager.isEnabled(context)) {
                        emptyList<Map<String, Any?>>()
                    } else {
                        MonitoringManager.detectNewApps(context, notify = true)
                            .map { appToMap(it) }
                    }
                }
            }
            "resetMonitoringBaseline" -> {
                runInBackground(result) {
                    MonitoringManager.takeBaselineSnapshot(context)
                    true
                }
            }
            "ensureMonitoringWork" -> {
                // Re-schedule WorkManager without re-taking the
                // baseline (so a lost schedule never consumes a
                // pending new-app detection). Used on app start.
                runInBackground(result) {
                    MonitoringManager.ensurePeriodicCheck(context)
                    true
                }
            }
            "getBackendUrl" -> {
                result.success(BackendSettings.getBackendUrl(context))
            }
            "setBackendUrl" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "url is required.", null)
                } else {
                    result.success(BackendSettings.setBackendUrl(context, url.trim()))
                }
            }
            "getNotificationChannelState" -> {
                result.success(
                    mapOf<String, Any?>(
                        "notificationsGranted" to NotificationHelper.areNotificationsEnabled(context),
                        "channelId" to NotificationHelper.HIGH_CHANNEL_ID,
                        "channelImportance" to NotificationHelper.channelImportance(context),
                        "headsUpAvailable" to NotificationHelper.headsUpAvailable(context),
                    ),
                )
            }
            "openNotificationSettings" -> {
                result.success(NotificationHelper.openNotificationSettings(context))
            }
            "openUrl" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "url is required.", null)
                } else {
                    result.success(openUrl(url.trim()))
                }
            }
            "recordScanDecision" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "packageName is required.", null)
                } else {
                    MonitoringManager.recordScanDecision(context, packageName)
                    result.success(true)
                }
            }
            "hasScanDecision" -> {
                val packageName = call.argument<String>("packageName")
                result.success(
                    packageName != null &&
                        MonitoringManager.hasScanDecision(context, packageName),
                )
            }
            else -> result.notImplemented()
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        val act = activity
        if (act == null) {
            result.error(
                "NO_ACTIVITY",
                "Open PrivacyLens and try again — Android needs a visible screen to ask for notification permission.",
                null,
            )
            return
        }
        // Only one permission request may be in flight at a time.
        if (pendingPermissionResult != null) {
            result.error("IN_PROGRESS", "A permission request is already open.", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            act,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            NOTIFICATION_PERMISSION_REQUEST_CODE,
        )
    }

    /** Opens Android Settings for one app. Never changes permissions. */
    private fun openAppSettings(packageName: String): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", packageName, null)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Opens a URL in the browser. Only http/https URLs are opened. */
    private fun openUrl(url: String): Boolean {
        val uri = runCatching { Uri.parse(url) }.getOrNull() ?: return false
        if (uri.scheme != "http" && uri.scheme != "https") return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Runs [block] off the main thread and delivers its value/error on the main thread. */
    private fun runInBackground(result: MethodChannel.Result, block: () -> Any?) {
        val mainHandler = Handler(Looper.getMainLooper())
        Thread {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: PackageManager.NameNotFoundException) {
                mainHandler.post {
                    result.error("APP_NOT_FOUND", "App not found: ${e.message}", null)
                }
            } catch (e: SecurityException) {
                mainHandler.post {
                    result.error(
                        "PERMISSION_ERROR",
                        "Android refused access: ${e.message}",
                        null,
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("CHANNEL_ERROR", e.message ?: "Unknown native error.", null)
                }
            }
        }.start()
    }

    private fun appToMap(app: MonitoringManager.SnapshotApp): Map<String, Any?> {
        return mapOf<String, Any?>(
            "packageName" to app.packageName,
            "appName" to app.appName,
            "isSystemApp" to app.isSystemApp,
            "versionName" to app.versionName,
            "iconBase64" to null,
        )
    }

    private fun getInstalledApps(includeIcons: Boolean): List<Map<String, Any?>> {
        val pm = context.packageManager
        val apps: List<ApplicationInfo> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledApplications(0)
        }

        // The version lookup stays here (one getPackageInfo per app)
        // because the list must keep showing real version data.
        // It runs on a background thread, so it does not block the UI;
        // the skipped frames in Phase 1 came from encoding 422 icons
        // into one channel message, not from this lookup. Icons are
        // now lazy (see getAppIcon), which is the actual fix.
        return apps
            .map { info ->
                val label = pm.getApplicationLabel(info)?.toString() ?: info.packageName
                val version = runCatching { packageVersion(info.packageName) }.getOrNull()
                mapOf<String, Any?>(
                    "packageName" to info.packageName,
                    "appName" to label,
                    "isSystemApp" to ((info.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                    "versionName" to version,
                    "iconBase64" to if (includeIcons) {
                        runCatching { iconBase64(pm, info) }.getOrNull()
                    } else {
                        null
                    },
                )
            }
            .sortedBy { (it["appName"] as? String)?.lowercase() ?: "" }
    }

    private fun packageVersion(packageName: String): String? {
        val pm = context.packageManager
        val info: PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(packageName, 0)
        }
        return info.versionName
    }

    private fun getAppIcon(packageName: String): String? {
        val pm = context.packageManager
        val info: ApplicationInfo = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getApplicationInfo(
                    packageName,
                    PackageManager.ApplicationInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                pm.getApplicationInfo(packageName, 0)
            }
        } catch (_: PackageManager.NameNotFoundException) {
            return null
        }
        return runCatching { iconBase64(pm, info) }.getOrNull()
    }

    private fun getAppPermissions(packageName: String): Map<String, Any?> {
        val pm = context.packageManager
        val info: PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS)
        }

        val appInfo = info.applicationInfo
        val appName = appInfo?.let { pm.getApplicationLabel(it)?.toString() } ?: packageName
        val requested = info.requestedPermissions ?: emptyArray()
        val flags = info.requestedPermissionsFlags ?: IntArray(0)

        val permissions = requested.mapIndexed { index, name ->
            val granted = index < flags.size &&
                (flags[index] and PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0
            val permInfo = runCatching { pm.getPermissionInfo(name, 0) }.getOrNull()
            mapOf<String, Any?>(
                "name" to name,
                "granted" to granted,
                "protectionLevel" to (permInfo?.let { protectionLevelName(it) } ?: "unknown"),
                "label" to permInfo?.let { runCatching { it.loadLabel(pm).toString() }.getOrNull() },
                "description" to permInfo?.let {
                    runCatching { it.loadDescription(pm)?.toString() }.getOrNull()
                },
                "group" to (permInfo?.group ?: ""),
            )
        }

        return mapOf<String, Any?>(
            "packageName" to packageName,
            "appName" to appName,
            "permissions" to permissions,
        )
    }

    private fun protectionLevelName(info: PermissionInfo): String {
        return when (info.protectionLevel and PermissionInfo.PROTECTION_MASK_BASE) {
            PermissionInfo.PROTECTION_DANGEROUS -> "dangerous"
            PermissionInfo.PROTECTION_SIGNATURE -> "signature"
            PermissionInfo.PROTECTION_SIGNATURE_OR_SYSTEM -> "signatureOrSystem"
            PermissionInfo.PROTECTION_NORMAL -> "normal"
            else -> "unknown"
        }
    }

    private fun getDeviceInfo(): Map<String, Any?> {
        return mapOf<String, Any?>(
            "sdkInt" to Build.VERSION.SDK_INT,
            "release" to Build.VERSION.RELEASE,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "supported" to (Build.VERSION.SDK_INT >= 26),
        )
    }

    /** App icon scaled to 96px and PNG/Base64 encoded. Null on any failure. */
    private fun iconBase64(pm: PackageManager, info: ApplicationInfo): String? {
        val drawable: Drawable = pm.getApplicationIcon(info)
        val bitmap = drawableToBitmap(drawable, 96) ?: return null
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
        return Base64.encodeToString(stream.toByteArray(), Base64.NO_WRAP)
    }

    private fun drawableToBitmap(drawable: Drawable, sizePx: Int): Bitmap? {
        return try {
            if (drawable is BitmapDrawable && drawable.bitmap != null) {
                val src = drawable.bitmap
                if (src.width == sizePx && src.height == sizePx) return src
                Bitmap.createScaledBitmap(src, sizePx, sizePx, true)
            } else {
                val bitmap = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bitmap)
                drawable.setBounds(0, 0, sizePx, sizePx)
                drawable.draw(canvas)
                bitmap
            }
        } catch (_: Exception) {
            null
        }
    }
}
