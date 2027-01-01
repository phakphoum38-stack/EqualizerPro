package com.example.equalizer_pro

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val captureChannel = "equalizer_pro/audio_capture"
    private val captureEvents = "equalizer_pro/audio_capture_events"
    private val requestCodeCapture = 7302
    private val requestCodeAudioPermission = 7303
    private var pendingCaptureResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, captureChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCaptureCapability" -> {
                        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
                        result.success(
                            mapOf(
                                "apiSupported" to supported,
                                "androidSdk" to Build.VERSION.SDK_INT,
                                "minimumSdk" to Build.VERSION_CODES.Q,
                                "requiresMediaProjectionConsent" to supported,
                                "captureStarted" to false,
                                "status" to if (supported) "consent_required" else "android_10_required",
                            ),
                        )
                    }
                    "requestCapture" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                            result.success(mapOf("status" to "unavailable", "captureStarted" to false))
                        } else if (pendingCaptureResult != null) {
                            result.error("consent_pending", "A capture consent request is already open.", null)
                        } else {
                            pendingCaptureResult = result
                            if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                                requestPermissions(
                                    arrayOf(Manifest.permission.RECORD_AUDIO),
                                    requestCodeAudioPermission,
                                )
                            } else {
                                launchProjectionConsent()
                            }
                        }
                    }
                    "stopCapture" -> {
                        stopService(Intent(this, AudioCaptureForegroundService::class.java).apply {
                            action = AudioCaptureForegroundService.ACTION_STOP
                        })
                        result.success(mapOf("status" to "stop_requested", "captureStarted" to false))
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, captureEvents)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    AudioCaptureEvents.sink = events
                }

                override fun onCancel(arguments: Any?) {
                    AudioCaptureEvents.sink = null
                }
            })
    }

    private fun launchProjectionConsent() {
        val manager = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(manager.createScreenCaptureIntent(), requestCodeCapture)
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != requestCodeAudioPermission) return
        val result = pendingCaptureResult ?: return
        if (grantResults.firstOrNull() != PackageManager.PERMISSION_GRANTED) {
            pendingCaptureResult = null
            result.success(mapOf("status" to "permission_denied", "captureStarted" to false))
            AudioCaptureEvents.emitState("permission_denied")
            return
        }
        launchProjectionConsent()
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != requestCodeCapture) return
        val result = pendingCaptureResult
        pendingCaptureResult = null
        if (result == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(mapOf("status" to "denied", "captureStarted" to false))
            AudioCaptureEvents.emitState("denied")
            return
        }

        val serviceIntent = Intent(this, AudioCaptureForegroundService::class.java).apply {
            action = AudioCaptureForegroundService.ACTION_START
            putExtra(AudioCaptureForegroundService.EXTRA_RESULT_CODE, resultCode)
            putExtra(AudioCaptureForegroundService.EXTRA_RESULT_DATA, data)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
        result.success(mapOf("status" to "consent_granted_starting", "captureStarted" to false))
    }

    override fun onDestroy() {
        pendingCaptureResult?.error("activity_destroyed", "Activity was destroyed before consent completed.", null)
        pendingCaptureResult = null
        AudioCaptureEvents.sink = null
        if (isFinishing) stopService(Intent(this, AudioCaptureForegroundService::class.java))
        super.onDestroy()
    }
}
