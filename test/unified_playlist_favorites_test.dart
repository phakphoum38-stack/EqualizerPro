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

  test('persists favorite state across store instances', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final library = LocalAudioLibrary(
      preferences,
      storage: _MemoryAudioStorage(),
    );
    final store = UnifiedPlaylistStore(preferences, library);

    var playlists = await store.create('Favorites');
    final playlistId = playlists.single.id;
    playlists = await store.addYoutube(
      playlistId,
      'https://youtu.be/dQw4w9WgXcQ',
    );
    final entryId = playlists.single.entries.single.id;

    playlists = await store.toggleFavorite(playlistId, entryId);
    expect(playlists.single.entries.single.isFavorite, isTrue);

    final restored = UnifiedPlaylistStore(preferences, library).load();
    expect(restored.single.entries.single.isFavorite, isTrue);

    playlists = await store.toggleFavorite(playlistId, entryId);
    expect(playlists.single.entries.single.isFavorite, isFalse);
  });
}
