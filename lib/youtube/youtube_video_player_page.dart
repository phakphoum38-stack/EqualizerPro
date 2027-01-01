import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Compliant in-app YouTube playback using YouTube's official IFrame Player.
/// This player does not expose decoded audio to EqualizerPro's DSP.
class YoutubeVideoPlayerPage extends StatefulWidget {
  const YoutubeVideoPlayerPage({super.key, required this.videoId});

  final String videoId;

  @override
  State<YoutubeVideoPlayerPage> createState() => _YoutubeVideoPlayerPageState();
}

class _YoutubeVideoPlayerPageState extends State<YoutubeVideoPlayerPage>
    with WidgetsBindingObserver {
  late final YoutubePlayerController _controller;
  bool _backgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _pauseForBackground();
      case AppLifecycleState.resumed:
        // Deliberately do not resume automatically. The user must press Play.
        _backgrounded = false;
    }
  }

  void _pauseForBackground() {
    if (_backgrounded) return;
    _backgrounded = true;
    _controller.pauseVideo();
  }

  @override
  void deactivate() {
    // Also pause when this route is covered or removed from the widget tree.
    _pauseForBackground();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('YouTube Video')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            YoutubePlayer(controller: _controller, aspectRatio: 16 / 9),
            const SizedBox(height: 16),
            Text(
              'YouTube playback',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'This video is played by the official YouTube embedded player. '
              'Playback pauses when EqualizerPro leaves the foreground. '
              'EqualizerPro cannot capture this player audio for its DSP; '
              'DSP is available for supported local or imported audio.',
            ),
          ],
        ),
      ),
    );
  }
}
