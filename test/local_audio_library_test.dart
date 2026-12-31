import 'dart:typed_data';

import 'package:equalizer_pro/library/local_audio_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage implements LocalAudioStorage {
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

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'stores metadata in preferences and bytes in private storage adapter',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = MemoryStorage();
      final library = LocalAudioLibrary(prefs, storage: storage);
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final track = await library.importBytes('demo.wav', bytes);

      expect(
        prefs.getString(LocalAudioLibrary.metadataKey),
        isNot(contains('AQIDBA')),
      );
      expect(storage.files[track.storageName], bytes);
      expect(await library.read(track), bytes);
    },
  );

  test(
    'deduplicates identical media and rejects unsupported or empty input',
    () async {
      final library = LocalAudioLibrary(
        await SharedPreferences.getInstance(),
        storage: MemoryStorage(),
      );
      final bytes = Uint8List.fromList([9, 8, 7]);
      final first = await library.importBytes('one.mp3', bytes);
      final duplicate = await library.importBytes('renamed.mp3', bytes);
      expect(duplicate.id, first.id);
      await expectLater(
        library.importBytes('script.exe', bytes),
        throwsFormatException,
      );
      await expectLater(
        library.importBytes('empty.wav', Uint8List(0)),
        throwsFormatException,
      );
      await expectLater(
        library.importBytes('audio', bytes),
        throwsFormatException,
      );
      await expectLater(
        library.importBytes('.mp3', bytes),
        throwsFormatException,
      );
      await expectLater(
        library.importBytes('audio.', bytes),
        throwsFormatException,
      );
    },
  );

  test('re-import repairs a missing or corrupted duplicate file', () async {
    final storage = MemoryStorage();
    final library = LocalAudioLibrary(
      await SharedPreferences.getInstance(),
      storage: storage,
    );
    final bytes = Uint8List.fromList([5, 6, 7]);
    final track = await library.importBytes('repair.mp3', bytes);
    storage.files[track.storageName] = Uint8List.fromList([0, 0, 0]);
    final restored = await library.importBytes('repair-again.mp3', bytes);
    expect(restored.id, track.id);
    expect(storage.files[track.storageName], bytes);
  });

  test('missing or modified files are reported unavailable', () async {
    final storage = MemoryStorage();
    final library = LocalAudioLibrary(
      await SharedPreferences.getInstance(),
      storage: storage,
    );
    final track = await library.importBytes(
      'voice.ogg',
      Uint8List.fromList([1, 2]),
    );
    storage.files.remove(track.storageName);
    expect(await library.read(track), isNull);
  });

  test('remove and reorder update persisted metadata', () async {
    final storage = MemoryStorage();
    final library = LocalAudioLibrary(
      await SharedPreferences.getInstance(),
      storage: storage,
    );
    final first = await library.importBytes(
      'first.wav',
      Uint8List.fromList([1]),
    );
    final second = await library.importBytes(
      'second.wav',
      Uint8List.fromList([2]),
    );
    await library.reorder(1, 0);
    expect(library.loadMetadata().first.id, second.id);
    await library.remove(first.id);
    expect(library.loadMetadata().map((track) => track.id), [second.id]);
  });
}
