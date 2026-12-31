import 'dart:async';
import 'dart:convert';

import 'package:equalizer_pro/ai/ai_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

void main() {
  final config = AiProviderConfig(
    endpoint: Uri.parse('https://api.example.test/assistant'),
    model: 'test-model',
    timeout: const Duration(milliseconds: 20),
  );

  test('sends prompt to proxy without a provider API key', () async {
    var called = false;
    final provider = HttpAiProvider(
      config: config,
      client: MockClient((request) async {
        called = true;
        expect(request.headers.containsKey('authorization'), isFalse);
        expect(jsonDecode(request.body), {
          'model': 'test-model',
          'input': 'hello',
        });
        return http.Response(jsonEncode({'output': 'provider response'}), 200);
      }),
    );
    expect(await provider.complete(' hello '), 'provider response');
    expect(called, isTrue);
    provider.close();
  });

  test('rejects empty prompts and empty responses', () async {
    final provider = HttpAiProvider(
      config: config,
      client: MockClient(
        (_) async => http.Response(jsonEncode({'output': '  '}), 200),
      ),
    );
    await expectLater(
      provider.complete('  '),
      throwsA(isA<AiProviderException>()),
    );
    await expectLater(
      provider.complete('question'),
      throwsA(isA<AiProviderException>()),
    );
    provider.close();
  });

  test(
    'maps rate limits, server errors and timeouts to safe messages',
    () async {
      final limited = HttpAiProvider(
        config: config,
        client: MockClient((_) async => http.Response('', 429)),
      );
      await expectLater(
        limited.complete('question'),
        throwsA(isA<AiProviderException>()),
      );
      limited.close();

      final failed = HttpAiProvider(
        config: config,
        client: MockClient((_) async => http.Response('secret-token', 500)),
      );
      await expectLater(
        failed.complete('question'),
        throwsA(isA<AiProviderException>()),
      );
      failed.close();

      final slow = HttpAiProvider(
        config: config,
        client: MockClient((_) => Completer<http.Response>().future),
      );
      await expectLater(
        slow.complete('question'),
        throwsA(isA<AiProviderException>()),
      );
      slow.close();
    },
  );
}
