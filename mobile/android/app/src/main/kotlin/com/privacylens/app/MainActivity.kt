package com.privacylens.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Register the native scanner plugin. It is an app-local
        // FlutterPlugin (not a pub package), so manual registration
        // is required.
        flutterEngine.plugins.add(AppScannerPlugin())
    }
}
