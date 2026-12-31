import 'package:equalizer_pro/ai/ai_provider.dart';
import 'package:equalizer_pro/features/ai/presentation/pages/ai_assistant_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAiProvider implements AiProvider {
  _FakeAiProvider(this.result);

  final String result;
  String? prompt;

  @override
  Future<String> complete(String value) async {
    prompt = value;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'uses the configured provider and displays its response',
    (tester) async {
    final provider = _FakeAiProvider('Use a gentle 2 dB bass lift.');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AiAssistantTab(provider: provider)),
      ),
    );
    await tester.enterText(find.byType(TextField), 'ช่วยปรับเบส');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(provider.prompt, 'ช่วยปรับเบส');
    expect(find.textContaining('gentle 2 dB bass lift'), findsOneWidget);
  });

  testWidgets(
    'falls back to the offline guide without a provider',
    (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AiAssistantTab()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'เบสแน่น');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.textContaining('คำแนะนำสำหรับ: เบสแน่น'), findsOneWidget);
    expect(find.textContaining('โหมดออฟไลน์'), findsOneWidget);
  });
}
