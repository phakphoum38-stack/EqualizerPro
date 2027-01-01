import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'studio/studio_audio_handler.dart';

import 'studio/studio_controller.dart';
import 'studio/studio_shell.dart';
import 'app/theme/app_theme.dart';
import 'youtube/youtube_playback_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EqualizerAudioHandler? audioHandler;
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    audioHandler = await AudioService.init<EqualizerAudioHandler>(
      builder: EqualizerAudioHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.phakphum.equalizer_pro.playback',
        androidNotificationChannelName: 'EqualizerPro playback',
        androidNotificationOngoing: true,
      ),
    );
  }
  runApp(EqualizerPro(audioHandler: audioHandler));
}

class EqualizerPro extends StatelessWidget {
  const EqualizerPro({super.key, this.audioEnabled = true, this.audioHandler});

  final bool audioEnabled;
  final EqualizerAudioHandler? audioHandler;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => StudioController(
            audioEnabled: audioEnabled,
            audioHandler: audioHandler,
          )..initialize(),
        ),
        ChangeNotifierProvider(create: (_) => YoutubePlaybackController()),
      ],
      child: MaterialApp(
        title: 'Equalizer Pro',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: AppTheme.dark,
        home: const StudioShell(),
      ),
    );
  }
}
