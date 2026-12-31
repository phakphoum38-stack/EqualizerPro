import 'package:equalizer_pro/studio/studio_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('StudioController state', () {
    test('starts with ten finite equalizer bands in frequency order', () {
      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);

      expect(controller.bands, hasLength(10));
      expect(
        controller.bands.map((band) => band.frequency).toList(),
        ['32', '64', '125', '250', '500', '1K', '2K', '4K', '8K', '16K'],
      );
      expect(controller.bands.every((band) => band.gain.isFinite), isTrue);
    });

    test('restores saved equalizer and effect settings without starting audio',
        () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        'eq.gains',
        List.generate(10, (index) => (index - 5).toString()),
      );
      await preferences.setDouble('effect.bass', 0.7);
      await preferences.setDouble('effect.spatial', 0.8);
      await preferences.setDouble('effect.width', 0.4);
      await preferences.setDouble('effect.output', 0.6);
      await preferences.setBool('effect.normalize', false);
      await preferences.setBool('effect.warm', true);
      await preferences.setBool('eq.enabled', false);
      await preferences.setString('eq.preset', 'Restored profile');

      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.bands.first.gain, -5);
      expect(controller.bands.last.gain, 4);
      expect(controller.bassBoost, 0.7);
      expect(controller.spatialAudio, 0.8);
      expect(controller.stereoWidth, 0.4);
      expect(controller.outputGain, 0.6);
      expect(controller.normalize, isFalse);
      expect(controller.warmSaturation, isTrue);
      expect(controller.equalizerEnabled, isFalse);
      expect(controller.activePresetName, 'Restored profile');
      expect(controller.isEngineReady, isFalse);
    });

    test('applies a built-in preset by stable band identity', () async {
      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);

      controller.reorderBand(0, 9);
      controller.applyPreset(StudioController.builtInPresets[4]);

      expect(controller.activePresetName, 'Studio Flat');
      expect(controller.bands.every((band) => band.gain == 0), isTrue);
      expect(controller.message, contains('Studio Flat'));
      expect(
        controller.bands.map((band) => band.id).toList(),
        [
          'band-1',
          'band-2',
          'band-3',
          'band-4',
          'band-5',
          'band-6',
          'band-7',
          'band-8',
          'band-9',
          'band-0',
        ],
      );
    });

    test('saves a trimmed custom preset and ignores blank names', () {
      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);

      controller.saveCustomPreset('   ');
      expect(controller.customPresets, isEmpty);

      controller.updateBand(0, 7.25);
      controller.saveCustomPreset('  My Mix  ');

      expect(controller.customPresets, hasLength(1));
      expect(controller.customPresets.single.name, 'My Mix');
      expect(controller.customPresets.single.isCustom, isTrue);
      expect(controller.customPresets.single.gains.first, 7.25);
      expect(controller.activePresetName, 'My Mix');
    });

    test('clamps playback progress and handles an empty duration', () {
      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);

      expect(controller.progress, 0);
      controller.duration = const Duration(seconds: 10);
      controller.position = const Duration(seconds: 5);
      expect(controller.progress, 0.5);

      controller.position = const Duration(seconds: 20);
      expect(controller.progress, 1);
    });

    test('keeps playback stopped when the audio engine is disabled', () async {
      final controller = StudioController(audioEnabled: false);
      addTearDown(controller.dispose);

      await controller.togglePlayback();

      expect(controller.isPlaying, isFalse);
      expect(controller.message, 'Drop an audio file here first.');
    });
  });
}
