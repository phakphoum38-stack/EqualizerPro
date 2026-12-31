import 'package:equalizer_pro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openMoreTools(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const EqualizerPro(audioEnabled: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More tools'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Help opens and returns to Studio on a narrow mobile layout',
    (tester) async {
      await openMoreTools(tester, const Size(390, 844));
      await tester.tap(find.text('Help'));
      await tester.pumpAndSettle();
      expect(find.text('Help & guide'), findsOneWidget);
      expect(find.text('Getting started'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Sound studio'), findsOneWidget);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'GitHub PR Workspace opens and returns on a desktop layout',
    (tester) async {
      await openMoreTools(tester, const Size(1440, 1000));
      await tester.tap(find.text('GitHub PR Workspace'));
      await tester.pumpAndSettle();
      expect(find.text('GitHub PR Workspace'), findsOneWidget);
      expect(find.textContaining('Pull Request'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Sound studio'), findsOneWidget);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
