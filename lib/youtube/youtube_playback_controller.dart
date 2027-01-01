import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

typedef YoutubePlayerControllerFactory =
    YoutubePlayerController Function(String videoId);

/// Owns the single official embedded YouTube player used by Studio.
///
/// This controller stores metadata and playback state only. It does not
/// expose the embedded player's audio samples to the local DSP engine.
class YoutubePlaybackController extends ChangeNotifier
    with WidgetsBindingObserver {
  YoutubePlaybackController({YoutubePlayerControllerFactory? playerFactory})
    : _playerFactory = playerFactory ?? _createPlayer {
    WidgetsBinding.instance.addObserver(this);
  }

  final YoutubePlayerControllerFactory _playerFactory;
  YoutubePlayerController? _playerController;
  String? videoId;
  String? title;
  String? channelTitle;
  List<String> queueIds = const [];
  List<String> queueTitles = const [];
  int queueIndex = -1;
  bool shuffle = false;
  bool isPlaying = false;

  static YoutubePlayerController _createPlayer(String videoId) {
    return YoutubePlayerController.fromVideoId(
      videoId: videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  bool get hasVideo => _playerController != null;
  YoutubePlayerController? get playerController => _playerController;

  Future<void> playVideo({
    required String videoId,
    required String title,
    required String channelTitle,
  }) async {
    final previous = _playerController;
    _playerController = null;
    if (previous != null) await previous.close();
    _playerController = _playerFactory(videoId);
    this.videoId = videoId;
    this.title = title;
    this.channelTitle = channelTitle;
    isPlaying = true;
    notifyListeners();
  }

  void setQueue(List<String> ids, List<String> titles, int index) {
    queueIds = ids;
    queueTitles = titles;
    queueIndex = index;
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    final player = _playerController;
    if (player == null) return;
    if (isPlaying) {
      await player.pauseVideo();
    } else {
      await player.playVideo();
    }
    isPlaying = !isPlaying;
    notifyListeners();
  }

  Future<void> playNext() => _playOffset(1);

  Future<void> playPrevious() => _playOffset(-1);

  Future<void> _playOffset(int offset) async {
    if (queueIds.isEmpty) return;
    final next = shuffle
        ? math.Random().nextInt(queueIds.length)
        : (queueIndex + offset) % queueIds.length;
    queueIndex = next < 0 ? next + queueIds.length : next;
    await playVideo(
      videoId: queueIds[queueIndex],
      title: queueTitles[queueIndex],
      channelTitle: 'YouTube',
    );
  }

  void pauseForHiddenPage() {
    final player = _playerController;
    if (player != null) unawaited(player.pauseVideo());
  }

  void clear() {
    final previous = _playerController;
    _playerController = null;
    videoId = null;
    title = null;
    channelTitle = null;
    if (previous != null) unawaited(previous.close());
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        pauseForHiddenPage();
      case AppLifecycleState.resumed:
        // Do not auto-resume embedded YouTube playback.
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final player = _playerController;
    _playerController = null;
    if (player != null) unawaited(player.close());
    super.dispose();
  }
}
