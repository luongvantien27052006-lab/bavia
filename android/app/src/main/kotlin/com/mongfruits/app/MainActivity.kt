package com.mongfruits.app

import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Mã thiết bị (ANDROID_ID): giữ nguyên khi gỡ/cài lại app -> dùng chống
        // tạo tài khoản ảo (tối đa 3 tài khoản / máy, mời bạn hợp lệ).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mong/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "androidId") {
                    result.success(
                        Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                    )
                } else {
                    result.notImplemented()
                }
            }
    }
}
