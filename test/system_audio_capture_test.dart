import 'package:equalizer_pro/audio/system_audio_capture.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SystemAudioCaptureCapability', () {
    test('does not report capture active from API support alone', () {
      final capability = SystemAudioCaptureCapability.fromMap({
        'apiSupported': true,
        'androidSdk': 35,
        'minimumSdk': 29,
        'requiresMediaProjectionConsent': true,
        'captureStarted': false,
        'status': 'consent_required',
      });
      expect(capability.apiSupported, isTrue);
      expect(capability.requiresMediaProjectionConsent, isTrue);
      expect(capability.captureStarted, isFalse);
      expect(capability.readyForCapture, isFalse);
    });

    test('reports ready only after consented capture actually starts', () {
      final capability = SystemAudioCaptureCapability.fromMap({
        'apiSupported': true,
        'androidSdk': 35,
        'minimumSdk': 29,
        'requiresMediaProjectionConsent': true,
        'captureStarted': true,
        'status': 'capturing',
      });
      expect(capability.apiSupported, isTrue);
      expect(capability.captureStarted, isTrue);
      expect(capability.readyForCapture, isTrue);
    });

    test('reports old Android as unsupported', () {
      final capability = SystemAudioCaptureCapability.fromMap({
        'apiSupported': false,
        'androidSdk': 28,
        'minimumSdk': 29,
        'requiresMediaProjectionConsent': false,
        'captureStarted': false,
        'status': 'android_10_required',
      });
      expect(capability.apiSupported, isFalse);
      expect(capability.readyForCapture, isFalse);
    });
  });

  group('SystemAudioCapture platform guards', () {
    const channel = MethodChannel('equalizer_pro/audio_capture');

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('does not request capture on iOS', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final result = await SystemAudioCapture().requestCapture();
      expect(result['status'], 'android_only');
      expect(result['captureStarted'], isFalse);
    });

    test('forwards explicit Android consent request to native bridge', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'requestCapture');
            return {
              'status': 'consent_granted_starting',
              'captureStarted': false,
            };
          });

      final result = await SystemAudioCapture().requestCapture();
      expect(result['status'], 'consent_granted_starting');
      expect(result['captureStarted'], isFalse);
    });

    test('forwards stop request to native bridge', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'stopCapture');
            return {'status': 'stop_requested', 'captureStarted': false};
          });

      final result = await SystemAudioCapture().stopCapture();
      expect(result['status'], 'stop_requested');
    });
  });
}
