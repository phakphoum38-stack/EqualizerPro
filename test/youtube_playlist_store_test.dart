import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:equalizer_pro/youtube/youtube_playlist_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('YoutubePlaylistStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('persists canonical links across store instances', () async {
      final store = YoutubePlaylistStore(await SharedPreferences.getInstance());
      final list = await store.create('Road trip');
      await store.add(list.single.id, 'https://youtu.be/dQw4w9WgXcQ?t=30');
      final restored = YoutubePlaylistStore(
        await SharedPreferences.getInstance(),
      ).load();
      expect(restored.single.name, 'Road trip');
      expect(restored.single.entries.single.videoId, 'dQw4w9WgXcQ');
      expect(
        restored.single.entries.single.url,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
    });

    test('persists search result metadata with a saved video link', () async {
      final store = YoutubePlaylistStore(await SharedPreferences.getInstance());
      final playlist = (await store.create('Search results')).single;
      await store.add(
        playlist.id,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        title: 'Video title',
        channelTitle: 'Artist channel',
        thumbnailUrl: 'https://img.example.test/thumb.jpg',
      );

      final restored = YoutubePlaylistStore(
        await SharedPreferences.getInstance(),
      ).load();
      final entry = restored.single.entries.single;
      expect(entry.title, 'Video title');
      expect(entry.channelTitle, 'Artist channel');
      expect(entry.thumbnailUrl, 'https://img.example.test/thumb.jpg');
    });

    test('rejects invalid links and duplicate playlist names', () async {
      final store = YoutubePlaylistStore(await SharedPreferences.getInstance());
      final list = await store.create('Favorites');
      await expectLater(
        store.add(list.single.id, 'https://example.com/song.mp3'),
        throwsFormatException,
      );
      await expectLater(store.create('favorites'), throwsStateError);
    });

    test('renames a playlist and persists the new name', () async {
      final store = YoutubePlaylistStore(await SharedPreferences.getInstance());
      final list = await store.create('Before');
      await store.rename(list.single.id, 'After');
      expect(store.load().single.name, 'After');
      final other = await store.create('Second');
      await expectLater(store.rename(other.last.id, 'after'), throwsStateError);
    });

    test('supports reorder and remove', () async {
      final store = YoutubePlaylistStore(await SharedPreferences.getInstance());
      final list = (await store.create('Queue')).single;
      await store.add(list.id, 'https://youtu.be/dQw4w9WgXcQ');
      await store.add(list.id, 'https://youtu.be/9bZkp7q19f0');
      var result = await store.reorder(list.id, 0, 1);
      expect(result.single.entries.first.videoId, '9bZkp7q19f0');
      result = await store.remove(list.id, result.single.entries.first.id);
      expect(result.single.entries.single.videoId, 'dQw4w9WgXcQ');
    });
  });
}
