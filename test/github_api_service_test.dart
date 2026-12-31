import 'dart:convert';

import 'package:equalizer_pro/core/github/github_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'PR workspace performs a read-only GET and parses pull requests',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.body, isEmpty);
        expect(
          request.url.path,
          '/repos/phakphum12345/EqualizerPro-player/pulls',
        );
        expect(request.url.queryParameters['state'], 'open');
        expect(
          request.headers['Authorization'],
          'Bearer temporary-test-token',
        );
        return http.Response(
          jsonEncode([
            {
              'number': 12,
              'title': 'Example PR',
              'head': {'ref': 'feature/example'},
              'base': {'ref': 'main'},
            }
          ]),
          200,
        );
      });
      final service = GitHubApiService(
        token: 'temporary-test-token',
        client: client,
      );
      final prs = await service.listPullRequests();
      expect(prs.single['number'], 12);
      expect(prs.single['branch'], 'feature/example');
      service.close();
    },
  );

  test(
    'non-success responses return an empty list without leaking body',
    () async {
      final service = GitHubApiService(
        token: 'temporary-test-token',
        client: MockClient(
          (_) async => http.Response('sensitive server detail', 403),
        ),
      );
      expect(await service.listPullRequests(), isEmpty);
      service.close();
    },
  );
}
