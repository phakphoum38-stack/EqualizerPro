import 'package:equalizer_pro/youtube/youtube_playback_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

// Verify the embedded player pauses at foreground boundaries.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pauses the selected video on background', () async {
    final fake = _FakeYoutubePlayerController();
    final controller = YoutubePlaybackController(playerFactory: (_) => fake);

    await controller.playVideo(
      videoId: 'M7lc1UVf-VE',
      title: 'Example video',
      channelTitle: 'Example channel',
    );

    expect(controller.hasVideo, isTrue);
    expect(controller.videoId, 'M7lc1UVf-VE');
    expect(controller.title, 'Example video');
    expect(controller.channelTitle, 'Example channel');

    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(fake.pauseCount, 1);

    controller.clear();
    expect(controller.hasVideo, isFalse);
    expect(controller.videoId, isNull);
    expect(fake.closed, isTrue);

    controller.dispose();
  });
}

class _FakeYoutubePlayerController implements YoutubePlayerController {
  int pauseCount = 0;
  bool closed = false;

  @override
  Future<void> pauseVideo() async {
    pauseCount++;
  }

  @override
  Future<void> close() async {
    closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
