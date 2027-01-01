import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Compliant in-app YouTube playback using YouTube's official IFrame Player.
/// This player does not expose the decoded audio to EqualizerPro's DSP.
class YoutubeVideoPlayerPage extends StatefulWidget {
  const YoutubeVideoPlayerPage({super.key, required this.videoId});

  final String videoId;

  @override
  State<YoutubeVideoPlayerPage> createState() => _YoutubeVideoPlayerPageState();
}

class _YoutubeVideoPlayerPageState extends State<YoutubeVideoPlayerPage> {
  late final YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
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
  void dispose() {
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
              'EqualizerPro cannot capture this player audio for its DSP.',
            ),
          ],
        ),
      ),
    );
  }
}
