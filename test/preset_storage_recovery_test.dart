import 'package:equalizer_pro/studio/studio_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'malformed saved preset JSON safely restores an empty custom list',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('eq.custom_presets', '{broken');
      final controller = StudioController(audioEnabled: false);
      await controller.initialize();
      expect(controller.customPresets, isEmpty);
      controller.dispose();
    },
  );

  test(
    'invalid saved preset shapes and out-of-range gains are handled safely',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'eq.custom_presets',
        '[{"name":"Bad","gains":[1,2]},{"name":"Clamped","gains":[99,99,99,99,99,99,99,99,99,99]}]',
      );
      final controller = StudioController(audioEnabled: false);
      await controller.initialize();
      expect(controller.customPresets, hasLength(1));
      expect(controller.customPresets.single.name, 'Clamped');
      expect(controller.customPresets.single.gains, everyElement(12));
      controller.dispose();
    },
  );

  test(
    'rejects built-in preset names and replaces custom names case-insensitively',
    () async {
      final controller = StudioController(audioEnabled: false);
      await controller.initialize();
      await controller.saveCustomPreset('Signature');
      expect(controller.customPresets, isEmpty);
      await controller.saveCustomPreset('My Preset');
      controller.updateBand(0, 4);
      await controller.saveCustomPreset('my preset');
      expect(controller.customPresets, hasLength(1));
      expect(controller.customPresets.single.gains.first, 4);
      controller.dispose();
    },
  );
}
