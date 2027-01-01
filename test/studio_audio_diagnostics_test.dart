import 'package:equalizer_pro/studio/studio_controller.dart';
import 'package:equalizer_pro/studio/studio_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// Diagnostics widget must remain truthful without a decoded local voice.
void main() {
  testWidgets('no source never reports DSP live', (tester) async {
    final controller = StudioController(audioEnabled: false);
    await tester.pumpWidget(
      ChangeNotifierProvider<StudioController>.value(
        value: controller,
        child: const MaterialApp(home: Scaffold(body: AudioDiagnosticsPanel())),
      ),
    );

    expect(find.text('DSP IDLE'), findsOneWidget);
    expect(find.text('No local source'), findsOneWidget);
    expect(find.text('Waiting for decoder'), findsOneWidget);
    expect(
      find.textContaining('YouTube embedded playback is separate'),
      findsOneWidget,
    );

    controller.dispose();
  });
}
