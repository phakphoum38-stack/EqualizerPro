import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reports Android's API-level capability only; it does not claim that
/// another app permits capture or that EqualizerPro is processing system audio.
@immutable
class SystemAudioCaptureCapability {
  const SystemAudioCaptureCapability({
    required this.apiSupported,
    required this.androidSdk,
    required this.minimumSdk,
    required this.requiresMediaProjectionConsent,
    required this.captureStarted,
    required this.status,
  });

  final bool apiSupported;
  final int androidSdk;
  final int minimumSdk;
  final bool requiresMediaProjectionConsent;
  final bool captureStarted;
  final String status;

  bool get readyForCapture =>
      apiSupported && requiresMediaProjectionConsent && captureStarted;

  factory SystemAudioCaptureCapability.fromMap(Map<Object?, Object?> map) =>
      SystemAudioCaptureCapability(
        apiSupported: map['apiSupported'] == true,
        androidSdk: map['androidSdk'] as int? ?? 0,
        minimumSdk: map['minimumSdk'] as int? ?? 29,
        requiresMediaProjectionConsent:
            map['requiresMediaProjectionConsent'] == true,
        captureStarted: map['captureStarted'] == true,
        status: map['status'] as String? ?? 'unknown',
      );
}

class SystemAudioCapture {
  static const EventChannel _events = EventChannel(\n    'equalizer_pro/audio_capture_events',\n  );\n  static const MethodChannel _channel = MethodChannel(
    'equalizer_pro/audio_capture',
  );

  Stream<Object?> get events => _events.receiveBroadcastStream();\n\n  Future<Map<Object?, Object?>> requestCapture() async {\n    if (defaultTargetPlatform != TargetPlatform.android) {\n      return const {'status': 'android_only', 'captureStarted': false};\n    }\n    return await _channel.invokeMapMethod<Object?, Object?>('requestCapture') ??\n        const {'status': 'unknown', 'captureStarted': false};\n  }\n\n  Future<Map<Object?, Object?>> stopCapture() async {\n    if (defaultTargetPlatform != TargetPlatform.android) {\n      return const {'status': 'android_only', 'captureStarted': false};\n    }\n    return await _channel.invokeMapMethod<Object?, Object?>('stopCapture') ??\n        const {'status': 'unknown', 'captureStarted': false};\n  }\n\n  Future<SystemAudioCaptureCapability> getCapability() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const SystemAudioCaptureCapability(
        apiSupported: false,
        androidSdk: 0,
        minimumSdk: 29,
        requiresMediaProjectionConsent: false,
        captureStarted: false,
        status: 'android_only',
      );
    }
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'getCaptureCapability',
      );
      if (result == null) {
        throw PlatformException(code: 'empty_capability');
      }
      return SystemAudioCaptureCapability.fromMap(result);
    } on MissingPluginException {
      return const SystemAudioCaptureCapability(
        apiSupported: false,
        androidSdk: 0,
        minimumSdk: 29,
        requiresMediaProjectionConsent: false,
        captureStarted: false,
        status: 'native_bridge_unavailable',
      );
    }
  }
}
