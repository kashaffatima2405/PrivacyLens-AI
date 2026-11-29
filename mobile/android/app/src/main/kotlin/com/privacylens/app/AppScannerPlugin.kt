package com.privacylens.app

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.PermissionInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Base64
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Native bridge for Phase 1.
 *
 * All data comes from Android PackageManager. Nothing is hardcoded,
 * no app list is invented, and no permission state is guessed.
 *
 * Work runs on a background thread so loading ~100+ app icons does
 * not block the UI thread; results are posted back on the main thread
 * by MethodChannel.
 *
 * Package visibility (Android 11+, API 30+):
 * getInstalledApplications() returns only apps visible to this app.
 * With QUERY_ALL_PACKAGES (declared in AndroidManifest.xml, sideload
 * demo only — Play Store requires a Permissions Declaration Form)
 * the full list is visible. Without it, the <queries> launcher
 * intent in the manifest still makes launcher apps visible.
 * See docs/LIMITATIONS.md. The Flutter UI discloses this.
 */
class AppScannerPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.privacylens/app_scanner")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getInstalledApps" -> runInBackground(result) { getInstalledApps() }
            "getAppPermissions" -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "packageName is required.", null)
                } else {
                    runInBackground(result) { getAppPermissions(packageName) }
                }
            }
            "getDeviceInfo" -> runInBackground(result) { getDeviceInfo() }
            else -> result.notImplemented()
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

    private fun getInstalledApps(): List<Map<String, Any?>> {
        val pm = context.packageManager
        val apps: List<ApplicationInfo> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledApplications(PackageManager.ApplicationInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledApplications(0)
        }

        return apps
            .map { info ->
                val label = pm.getApplicationLabel(info)?.toString() ?: info.packageName
                val version = runCatching { packageVersion(info.packageName) }.getOrNull()
                mapOf<String, Any?>(
                    "packageName" to info.packageName,
                    "appName" to label,
                    "isSystemApp" to ((info.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                    "versionName" to version,
                    "iconBase64" to runCatching { iconBase64(pm, info) }.getOrNull(),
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
