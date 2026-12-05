package com.trozovka.navbook

import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Gives the licence check this device's Android ID (hashed in Dart before use).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.trozovka/device").setMethodCallHandler { call, result ->
            if (call.method == "androidId") {
                result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: "")
            } else {
                result.notImplemented()
            }
        }
    }
}
