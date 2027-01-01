import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:equalizer_pro/youtube/youtube_metadata_api.dart';

void main() {
  group('YoutubeMetadataApi', () {
    test('maps search metadata and pagination from the proxy', () async {
      late Uri requestedUri;
      final client = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode({
            'items': [
              {
                'videoId': 'abcdefghijk',
                'title': 'Song title',
                'channelTitle': 'Artist',
                'watchUrl': 'https://www.youtube.com/watch?v=abcdefghijk',
                'thumbnails': {
                  'medium': {'url': 'https://img.example.test/thumb.jpg'},
                },
              },
            ],
            'nextPageToken': 'next-token',
          }),
          200,
        );
      });
      final api = YoutubeMetadataApi(
        client: client,
        baseUrl: 'https://api.example.test/',
      );

      final page = await api.search('  song title  ', pageToken: 'previous');

      expect(requestedUri.path, '/v1/youtube/search');
      expect(requestedUri.queryParameters['q'], 'song title');
      expect(requestedUri.queryParameters['pageToken'], 'previous');
      expect(page.items.single.videoId, 'abcdefghijk');
      expect(page.items.single.title, 'Song title');
      expect(
        page.items.single.thumbnailUrl,
        'https://img.example.test/thumb.jpg',
      );
      expect(page.nextPageToken, 'next-token');
    });

    test('requests playlist items using playlist ID and page token', () async {
      late Uri requestedUri;
      final api = YoutubeMetadataApi(
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(jsonEncode({'items': []}), 200);
        }),
        baseUrl: 'https://api.example.test',
      );

      await api.playlistItems('PL1234567890', pageToken: 'page-2');

      expect(requestedUri.path, '/v1/youtube/playlist-items');
      expect(requestedUri.queryParameters['playlistId'], 'PL1234567890');
      expect(requestedUri.queryParameters['pageToken'], 'page-2');
    });

    test('surfaces quota errors as a typed exception', () async {
      final api = YoutubeMetadataApi(
        client: MockClient(
          (_) async =>
              http.Response(jsonEncode({'error': 'quotaExceeded'}), 429),
        ),
        baseUrl: 'https://api.example.test',
      );

      await expectLater(
        api.search('song'),
        throwsA(
          isA<YoutubeApiException>()
              .having((error) => error.statusCode, 'statusCode', 429)
              .having((error) => error.code, 'code', 'quotaExceeded'),
        ),
      );
    });

    test('fails clearly when no proxy base URL is configured', () async {
      final api = YoutubeMetadataApi(
        client: MockClient((_) async => http.Response('{}', 200)),
        baseUrl: '',
      );

      await expectLater(
        api.search('song'),
        throwsA(
          isA<YoutubeApiException>().having(
            (error) => error.code,
            'code',
            'provider_not_configured',
          ),
        ),
      );
    });
  });
}
