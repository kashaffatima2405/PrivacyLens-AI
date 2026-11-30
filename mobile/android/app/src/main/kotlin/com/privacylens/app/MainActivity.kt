package com.privacylens.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    companion object {
        @Volatile
        private var pendingScanPackage: String? = null

        /** Returns the pending package once, then clears it. */
        fun takePendingScanPackage(): String? {
            val value = pendingScanPackage
            pendingScanPackage = null
            return value
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        storeScanPackageFromIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        storeScanPackageFromIntent(intent)
    }

    private fun storeScanPackageFromIntent(intent: Intent?) {
        val packageName = intent?.getStringExtra(NotificationHelper.EXTRA_PACKAGE)
        if (!packageName.isNullOrBlank()) {
            pendingScanPackage = packageName
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Register the native scanner plugin. It is an app-local
        // FlutterPlugin (not a pub package), so manual registration
        // is required.
        flutterEngine.plugins.add(AppScannerPlugin())
        flutterEngine.plugins.add(ScannerPlugin())
        // Phase 8: voice output (TTS) and voice commands (STT beta).
        flutterEngine.plugins.add(VoicePlugin())
    }
}
