import 'dart:typed_data';

import 'package:equalizer_pro/library/local_audio_library.dart';
import 'package:equalizer_pro/playlist/unified_playlist_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryAudioStorage implements LocalAudioStorage {
  final Map<String, Uint8List> files = {};

  @override
  Future<void> write(String name, Uint8List bytes) async {
    files[name] = Uint8List.fromList(bytes);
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

  late SharedPreferences preferences;
  late LocalAudioLibrary library;
  late UnifiedPlaylistStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    library = LocalAudioLibrary(preferences, storage: _MemoryAudioStorage());
    store = UnifiedPlaylistStore(preferences, library);
  });

  test(
    'stores local audio references and YouTube links in one ordered list',
    () async {
      final track = await library.importBytes(
        'sample.wav',
        Uint8List.fromList([1, 2, 3, 4]),
      );
      var playlists = await store.create('Mixed');
      final playlistId = playlists.single.id;

      playlists = await store.addLocal(playlistId, track.id);
      playlists = await store.addYoutube(
        playlistId,
        'https://youtu.be/dQw4w9WgXcQ',
      );

      final entries = playlists.single.entries;
      expect(entries.map((e) => e.source).toList(), [
        PlaylistSource.localAudio,
        PlaylistSource.youtubeLink,
      ]);
      expect(entries.first.sourceId, track.id);
      expect(entries.last.url, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      expect(
        preferences.getString(UnifiedPlaylistStore.storageKey),
        contains('youtubeLink'),
      );
    },
  );

  test('prevents duplicate entries and supports reorder/remove', () async {
    var playlists = await store.create('Queue');
    final id = playlists.single.id;
    playlists = await store.addYoutube(id, 'https://youtu.be/dQw4w9WgXcQ');
    playlists = await store.addYoutube(
      id,
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
    );
    expect(playlists.single.entries, hasLength(1));

    playlists = await store.addYoutube(id, 'https://youtu.be/aqz-KE-bpKQ');
    playlists = await store.reorder(id, 0, 1);
    expect(playlists.single.entries.first.sourceId, 'aqz-KE-bpKQ');

    playlists = await store.remove(id, playlists.single.entries.first.id);
    expect(playlists.single.entries, hasLength(1));
  });

  test('rejects invalid YouTube URLs', () async {
    final playlists = await store.create('Invalid');
    await expectLater(
      store.addYoutube(playlists.single.id, 'https://example.com/video'),
      throwsFormatException,
    );
  });

  test('restores persisted mixed playlists', () async {
    final playlists = await store.create('Persisted');
    await store.addYoutube(playlists.single.id, 'https://youtu.be/dQw4w9WgXcQ');

    final restored = UnifiedPlaylistStore(preferences, library).load();
    expect(restored.single.entries.single.source, PlaylistSource.youtubeLink);
  });
}
