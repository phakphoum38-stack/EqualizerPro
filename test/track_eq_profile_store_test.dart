import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:equalizer_pro/studio/track_eq_profile_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrackEqProfileStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('persists independent profiles by stable track ID', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = TrackEqProfileStore(preferences);
      await store.save({
        'track-a': TrackEqProfile(
          presetName: 'Deep Bass',
          gains: List<double>.filled(10, 5),
        ),
        'track-b': TrackEqProfile(
          presetName: 'Vocal Focus',
          gains: List<double>.filled(10, -3),
        ),
      });

      final restored = TrackEqProfileStore(
        await SharedPreferences.getInstance(),
      ).load(bandCount: 10);

      expect(restored.keys, containsAll(['track-a', 'track-b']));
      expect(restored['track-a']!.presetName, 'Deep Bass');
      expect(restored['track-a']!.gains, List<double>.filled(10, 5));
      expect(restored['track-b']!.presetName, 'Vocal Focus');
      expect(restored['track-b']!.gains, List<double>.filled(10, -3));
    });

    test('drops malformed profiles and clamps out-of-range gains', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        TrackEqProfileStore.storageKey,
        '{"bad":{"presetName":"Broken","gains":[1]},'
        '"good":{"presetName":"Custom","gains":[20,0,0,0,0,0,0,0,0,0]}}',
      );

      final restored = TrackEqProfileStore(preferences).load(bandCount: 10);

      expect(restored.keys, ['good']);
      expect(restored['good']!.gains.first, 12);
    });

    test(
      'saving a reduced profile map clears removed track profiles',
      () async {
        final preferences = await SharedPreferences.getInstance();
        final store = TrackEqProfileStore(preferences);
        final profile = TrackEqProfile(
          presetName: 'Deep Bass',
          gains: List<double>.filled(10, 4),
        );
        await store.save({'track-a': profile, 'track-b': profile});
        await store.save({'track-b': profile});

        final restored = store.load(bandCount: 10);
        expect(restored.keys, ['track-b']);
      },
    );

    test('returns an empty map for corrupt persisted JSON', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(TrackEqProfileStore.storageKey, '{bad json');
      expect(TrackEqProfileStore(preferences).load(bandCount: 10), isEmpty);
    });
  });
}
