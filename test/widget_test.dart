import 'package:equalizer_pro/main.dart';
import 'package:equalizer_pro/youtube/youtube_link.dart';
import 'package:equalizer_pro/studio/studio_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the complete sound studio', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();

    expect(find.text('Sound studio'), findsOneWidget);
    expect(find.text('10-band equalizer'), findsOneWidget);
    expect(find.text('Bass boost'), findsOneWidget);
    expect(find.text('Drop a track to begin'), findsOneWidget);
  });

  testWidgets('navigates between tabs and applies a preset', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('Sound profiles'), findsOneWidget);
    expect(find.text('Deep Bass'), findsOneWidget);

    await tester.tap(find.text('Deep Bass'));
    await tester.pumpAndSettle();
    expect(find.text('ACTIVE'), findsWidgets);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Your library'), findsOneWidget);
    expect(find.text('Your session is ready for music'), findsOneWidget);

    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();
    expect(find.text('YouTube playlists'), findsOneWidget);
    expect(find.text('Add a YouTube link'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('youtube-link-field')),
      'https://youtu.be/M7lc1UVf-VE',
    );
    await tester.tap(find.byKey(const Key('youtube-load-button')));
    await tester.pumpAndSettle();
    expect(find.text('YouTube · M7lc1UVf-VE'), findsOneWidget);
  });

  testWidgets('adapts navigation and content to a mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Sound studio'), findsOneWidget);

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('Sound profiles'), findsOneWidget);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Your library'), findsOneWidget);

    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();
    expect(find.text('YouTube playlists'), findsOneWidget);
    expect(find.text('Open YouTube'), findsOneWidget);
  });

  testWidgets('opens the offline EQ guide from the more-tools menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EQ Assistant'));
    await tester.pumpAndSettle();

    expect(find.text('EQ quick guide'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'อยากได้เบสแน่น');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.textContaining('เพิ่ม 32–64 Hz'), findsOneWidget);
  });

  test('persists custom presets across controller instances', () async {
    final first = StudioController(audioEnabled: false);
    await first.initialize();
    first.updateBand(0, 5.5);
    await first.saveCustomPreset('My headphones');
    first.updateBand(0, 6.25);
    await first.saveCustomPreset('My headphones');
    expect(first.customPresets, hasLength(1));

    final restored = StudioController(audioEnabled: false);
    await restored.initialize();

    expect(restored.customPresets, hasLength(1));
    expect(restored.customPresets.single.name, 'My headphones');
    expect(restored.customPresets.single.gains.first, 6.25);

    first.dispose();
    restored.dispose();
  });

  testWidgets('opens the offline EQ guide from the more-tools menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EQ Assistant'));
    await tester.pumpAndSettle();

    expect(find.text('EQ quick guide'), findsOneWidget);
    expect(
      find.textContaining('ยังไม่ได้เชื่อมต่อ AI provider'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'อยากได้เบสแน่น');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.textContaining('เพิ่ม 32–64 Hz'), findsOneWidget);
  });

  test('persists custom presets across controller instances', () async {
    final first = StudioController(audioEnabled: false);
    await first.initialize();
    first.updateBand(0, 5.5);
    await first.saveCustomPreset('My headphones');
    first.updateBand(0, 6.25);
    await first.saveCustomPreset('My headphones');
    expect(first.customPresets, hasLength(1));

    final restored = StudioController(audioEnabled: false);
    await restored.initialize();

    expect(restored.customPresets, hasLength(1));
    expect(restored.customPresets.single.name, 'My headphones');
    expect(restored.customPresets.single.gains.first, 6.25);

    first.dispose();
    restored.dispose();
  });

  test('parses common YouTube song and video links', () {
    final values = <String, String>{
      'https://www.youtube.com/watch?v=M7lc1UVf-VE': 'M7lc1UVf-VE',
      'https://music.youtube.com/watch?v=M7lc1UVf-VE&list=RDAMVM':
          'M7lc1UVf-VE',
      'https://youtu.be/M7lc1UVf-VE?t=5': 'M7lc1UVf-VE',
      'https://youtube.com/shorts/M7lc1UVf-VE': 'M7lc1UVf-VE',
      'youtube.com/live/M7lc1UVf-VE': 'M7lc1UVf-VE',
      'M7lc1UVf-VE': 'M7lc1UVf-VE',
    };

    for (final entry in values.entries) {
      expect(YoutubeLink.tryParse(entry.key)?.videoId, entry.value);
    }
    expect(YoutubeLink.tryParse('https://example.com/not-youtube'), isNull);
    expect(YoutubeLink.tryParse('not a video'), isNull);
  });
}
