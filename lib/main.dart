import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'studio/studio_audio_handler.dart';

import 'studio/studio_controller.dart';
import 'studio/studio_shell.dart';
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
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          fontFamily: 'Segoe UI',
          scaffoldBackgroundColor: const Color(0xFF080B11),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF9B7BFF),
            secondary: Color(0xFF45D9F5),
            surface: Color(0xFF111720),
            error: Color(0xFFFF6B6B),
          ),
          textTheme: const TextTheme(
            displaySmall: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.4,
              height: 1.05,
            ),
            headlineSmall: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
            titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            bodyMedium: TextStyle(fontSize: 14, height: 1.45),
            labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          sliderTheme: const SliderThemeData(
            activeTrackColor: Color(0xFF9B7BFF),
            inactiveTrackColor: Color(0xFF2B333F),
            thumbColor: Color(0xFFEDE7FF),
            overlayColor: Color(0x229B7BFF),
            trackHeight: 3,
          ),
          tooltipTheme: TooltipThemeData(
            decoration: BoxDecoration(
              color: const Color(0xFF202833),
              borderRadius: BorderRadius.circular(8),
            ),
            textStyle: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
        home: const StudioShell(),
      ),
    );
  }
}
