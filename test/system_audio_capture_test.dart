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
        'status': 'api_available_consent_and_dsp_pipeline_required',
      });
      expect(capability.apiSupported, isTrue);
      expect(capability.requiresMediaProjectionConsent, isTrue);
      expect(capability.captureStarted, isFalse);
      expect(capability.readyForCapture, isFalse);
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
    test('iOS reports external-app capture unsupported', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
      });

      final capability = await SystemAudioCapture().getCapability();

      expect(capability.apiSupported, isFalse);
      expect(capability.captureStarted, isFalse);
      expect(capability.readyForCapture, isFalse);
      expect(capability.status, 'android_only');
    });

    test('Android API probe does not claim capture before consent', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
      });
      const channel = MethodChannel('equalizer_pro/audio_capture');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'getCaptureCapability');
            return {
              'apiSupported': true,
              'androidSdk': 35,
              'minimumSdk': 29,
              'requiresMediaProjectionConsent': true,
              'captureStarted': false,
              'status': 'api_available_consent_and_dsp_pipeline_required',
            };
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final capability = await SystemAudioCapture().getCapability();

      expect(capability.apiSupported, isTrue);
      expect(capability.requiresMediaProjectionConsent, isTrue);
      expect(capability.captureStarted, isFalse);
      expect(capability.readyForCapture, isFalse);
    });
  });
}
