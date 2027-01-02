import 'dart:typed_data';

import 'package:equalizer_pro/library/local_audio_library.dart';
import 'package:equalizer_pro/studio/studio_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryAudioStorage implements LocalAudioStorage {
  final Map<String, Uint8List> files = {};

  @override
  Future<void> write(String name, Uint8List bytes) async {
    files[name] = bytes;
  }

  @override
  Future<Uint8List?> read(String name) async => files[name];

  @override
  Future<void> delete(String name) async {
    files.remove(name);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('controller restores imported local tracks after recreation', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = _MemoryAudioStorage();
    final firstLibrary = LocalAudioLibrary(prefs, storage: storage);
    final first = StudioController(
      audioEnabled: false,
      localAudioLibrary: firstLibrary,
    );
    await first.initialize();
    await first.addAudioBytes(
      'persist-me.wav',
      Uint8List.fromList([1, 2, 3, 4]),
    );
    expect(first.tracks, hasLength(1));
    first.dispose();

    final restoredLibrary = LocalAudioLibrary(prefs, storage: storage);
    final restored = StudioController(
      audioEnabled: false,
      localAudioLibrary: restoredLibrary,
    );
    await restored.initialize();
    expect(restored.tracks, hasLength(1));
    expect(restored.tracks.single.name, 'persist-me');
    expect(restored.tracks.single.isAvailable, isTrue);
    expect(restored.tracks.single.bytes, [1, 2, 3, 4]);

    storage.files.clear();
    final missingLibrary = LocalAudioLibrary(prefs, storage: storage);
    final missing = StudioController(
      audioEnabled: false,
      localAudioLibrary: missingLibrary,
    );
    await missing.initialize();
    expect(missing.tracks.single.isAvailable, isFalse);
    await missing.addAudioBytes(
      'persist-me.wav',
      Uint8List.fromList([1, 2, 3, 4]),
    );
    expect(missing.tracks, hasLength(1));
    expect(missing.tracks.single.isAvailable, isTrue);
    expect(missing.tracks.single.bytes, [1, 2, 3, 4]);
    restored.dispose();
    missing.dispose();
  });
}
