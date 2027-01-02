import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:equalizer_pro/studio/studio_audio_handler.dart';

void main() {
  group('EqualizerAudioHandler', () {
    test('forwards native transport commands to the local player', () async {
      final handler = EqualizerAudioHandler();
      var playCount = 0;
      var pauseCount = 0;
      var nextCount = 0;
      Duration? sought;

      handler.onPlay = () async {
        playCount++;
      };
      handler.onPause = () async {
        pauseCount++;
      };
      handler.onNext = () async {
        nextCount++;
      };
      handler.onSeek = (position) async {
        sought = position;
      };

      await handler.play();
      await handler.pause();
      await handler.skipToNext();
      await handler.seek(const Duration(seconds: 42));

      expect(playCount, 1);
      expect(pauseCount, 1);
      expect(nextCount, 1);
      expect(sought, const Duration(seconds: 42));
    });

    test(
      'publishes local track metadata and truthful playback state',
      () async {
        final handler = EqualizerAudioHandler();
        const item = MediaItem(
          id: 'local-track-1',
          title: 'Local song',
          artist: 'Local audio',
          duration: Duration(minutes: 3),
        );

        handler.publishQueue([item], currentIndex: 0);
        handler.publishPlaybackState(
          playing: true,
          position: const Duration(seconds: 12),
          duration: const Duration(minutes: 3),
          queueIndex: 0,
          repeat: false,
          shuffle: true,
        );

        expect(await handler.mediaItem.first, item);
        final state = await handler.playbackState.first;
        expect(state.playing, isTrue);
        expect(state.updatePosition, const Duration(seconds: 12));
        expect(state.bufferedPosition, const Duration(minutes: 3));
        expect(state.shuffleMode, AudioServiceShuffleMode.all);
        expect(state.repeatMode, AudioServiceRepeatMode.none);
        expect(state.queueIndex, 0);
      },
    );

    test(
      'clears the active item and reports idle when queue is empty',
      () async {
        final handler = EqualizerAudioHandler();
        handler.clearCurrentItem();

        expect(await handler.mediaItem.first, isNull);
        final state = await handler.playbackState.first;
        expect(state.playing, isFalse);
        expect(state.processingState, AudioProcessingState.idle);
      },
    );
  });
}
