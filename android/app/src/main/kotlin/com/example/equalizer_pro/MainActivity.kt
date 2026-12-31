package com.example.equalizer_pro

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val captureChannel = "equalizer_pro/audio_capture"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, captureChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCaptureCapability" -> {
                        val apiSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
                        result.success(
                            mapOf(
                                "apiSupported" to apiSupported,
                                "androidSdk" to Build.VERSION.SDK_INT,
                                "minimumSdk" to Build.VERSION_CODES.Q,
                                "requiresMediaProjectionConsent" to apiSupported,
                                "captureStarted" to false,
                                "status" to if (apiSupported) {
                                    "api_available_consent_and_dsp_pipeline_required"
                                } else {
                                    "android_10_required"
                                },
                            ),
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
