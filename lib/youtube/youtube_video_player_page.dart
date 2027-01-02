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
            const SizedBox(height: 20),
            const _YouTubeEqualizerNotice(),
          ],
        ),
      ),
    );
  }
}

class _YouTubeEqualizerNotice extends StatelessWidget {
  const _YouTubeEqualizerNotice();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF15152B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Equalizer',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x22EC4899),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'NOT ROUTED',
                    style: TextStyle(
                      color: Color(0xFFEC4899),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Switch(value: false, onChanged: null),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'YouTube embedded audio does not expose PCM to EqualizerPro. '
              'These controls are shown as a preview and are disabled; '
              'the app EQ remains available for supported local audio.',
              style: TextStyle(color: Color(0xFFA1A1C0), fontSize: 12),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Expanded(child: _ReadOnlyEqBand(label: '60')),
                Expanded(child: _ReadOnlyEqBand(label: '230')),
                Expanded(child: _ReadOnlyEqBand(label: '910')),
                Expanded(child: _ReadOnlyEqBand(label: '3.6K')),
                Expanded(child: _ReadOnlyEqBand(label: '14K')),
                Expanded(child: _ReadOnlyEqBand(label: 'Pre')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadOnlyEqBand extends StatelessWidget {
  const _ReadOnlyEqBand({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('0 dB', style: TextStyle(fontSize: 10)),
        const SizedBox(height: 4),
        SizedBox(
          height: 86,
          child: RotatedBox(
            quarterTurns: 3,
            child: Slider(value: 0, min: -12, max: 12, onChanged: null),
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Color(0xFFA1A1C0), fontSize: 10),
        ),
      ],
    );
  }
}
