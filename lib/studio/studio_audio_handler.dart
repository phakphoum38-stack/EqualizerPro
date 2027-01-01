import 'package:audio_service/audio_service.dart';

/// Bridges native media-session commands to the app's existing SoLoud player.
///
/// The handler owns notification/lock-screen metadata and transport controls;
/// the StudioController remains the single owner of the decoded audio and DSP
/// graph. It never accepts or publishes embedded YouTube media.
class EqualizerAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  Future<void> Function()? onPlay;
  Future<void> Function()? onPause;
  Future<void> Function()? onStop;
  Future<void> Function()? onPrevious;
  Future<void> Function()? onNext;
  Future<void> Function(Duration position)? onSeek;
  Future<void> Function(int index)? onSkipToQueueItem;

  void publishQueue(List<MediaItem> items, {int? currentIndex}) {
    queue.add(List<MediaItem>.unmodifiable(items));
    if (currentIndex != null &&
        currentIndex >= 0 &&
        currentIndex < items.length) {
      mediaItem.add(items[currentIndex]);
    }
  }

  void clearCurrentItem() {
    mediaItem.add(null);
    playbackState.add(
      playbackState.value.copyWith(
        controls: const [MediaControl.play],
        processingState: AudioProcessingState.idle,
        playing: false,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        queueIndex: null,
      ),
    );
  }

  void publishPlaybackState({
    required bool playing,
    required Duration position,
    required Duration duration,
    required int? queueIndex,
    required bool repeat,
    required bool shuffle,
  }) {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {MediaAction.seek},
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
        bufferedPosition: duration,
        speed: 1,
        queueIndex: queueIndex,
        repeatMode: repeat
            ? AudioServiceRepeatMode.one
            : AudioServiceRepeatMode.none,
        shuffleMode: shuffle
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
      ),
    );
  }

  @override
  Future<void> play() async => onPlay?.call();

  @override
  Future<void> pause() async => onPause?.call();

  @override
  Future<void> stop() async {
    await onStop?.call();
    await super.stop();
  }

  @override
  Future<void> skipToPrevious() async => onPrevious?.call();

  @override
  Future<void> skipToNext() async => onNext?.call();

  @override
  Future<void> seek(Duration position) async => onSeek?.call(position);

  @override
  Future<void> skipToQueueItem(int index) async =>
      onSkipToQueueItem?.call(index);
}
