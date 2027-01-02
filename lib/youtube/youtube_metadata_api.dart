import 'dart:convert';

import 'package:http/http.dart' as http;

class YoutubeVideoMetadata {
  const YoutubeVideoMetadata({
    required this.videoId,
    required this.title,
    required this.channelTitle,
    required this.watchUrl,
    this.thumbnailUrl,
    this.publishedAt,
  });

  final String videoId;
  final String title;
  final String channelTitle;
  final String watchUrl;
  final String? thumbnailUrl;
  final String? publishedAt;

  factory YoutubeVideoMetadata.fromJson(Map<String, dynamic> json) {
    final videoId = json['videoId'];
    if (videoId is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) {
      throw const FormatException('Invalid YouTube video metadata ID.');
    }
    final thumbnails = json['thumbnails'];
    String? thumbnailUrl;
    if (thumbnails is Map<String, dynamic>) {
      for (final quality in ['high', 'medium', 'default']) {
        final item = thumbnails[quality];
        if (item is Map<String, dynamic> && item['url'] is String) {
          thumbnailUrl = item['url'] as String;
          break;
        }
      }
    }
    return YoutubeVideoMetadata(
      videoId: videoId,
      title: json['title'] as String? ?? 'Untitled video',
      channelTitle: json['channelTitle'] as String? ?? '',
      watchUrl:
          json['watchUrl'] as String? ??
          'https://www.youtube.com/watch?v=$videoId',
      thumbnailUrl: thumbnailUrl,
      publishedAt: json['publishedAt'] as String?,
    );
  }
}

class YoutubeMetadataPage {
  const YoutubeMetadataPage({required this.items, this.nextPageToken});

  final List<YoutubeVideoMetadata> items;
  final String? nextPageToken;

  factory YoutubeMetadataPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Invalid YouTube metadata response.');
    }
    return YoutubeMetadataPage(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(YoutubeVideoMetadata.fromJson)
          .toList(growable: false),
      nextPageToken: json['nextPageToken'] as String?,
    );
  }
}

class YoutubeApiException implements Exception {
  const YoutubeApiException(this.statusCode, this.code);

  final int statusCode;
  final String code;

  @override
  String toString() => switch (code) {
    'provider_not_configured' => 'YouTube API service is not configured.',
    'quotaExceeded' || 'dailyLimitExceeded' =>
      'YouTube search quota has been reached. Try again later.',
    'rate_limited' => 'Too many requests. Wait a moment and try again.',
    _ => 'YouTube metadata request failed ($statusCode: $code).',
  };
}

/// Calls the app-owned metadata proxy; never stores or sends a YouTube API key.
class YoutubeMetadataApi {
  YoutubeMetadataApi({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      baseUrl = (baseUrl ?? _configuredBaseUrl).trim().replaceFirst(
        RegExp(r'/$'),
        '',
      );

  static const _configuredBaseUrl = String.fromEnvironment(
    'YOUTUBE_API_BASE_URL',
  );

  final http.Client _client;
  final bool _ownsClient;
  final String baseUrl;

  bool get isConfigured {
    final uri = Uri.tryParse(baseUrl);
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                (uri.host == 'localhost' || uri.host == '127.0.0.1')));
  }

  Future<YoutubeMetadataPage> search(String query, {String? pageToken}) =>
      _get('/v1/youtube/search', {'q': query.trim(), 'pageToken': ?pageToken});

  Future<YoutubeMetadataPage> playlistItems(
    String playlistId, {
    String? pageToken,
  }) => _get('/v1/youtube/playlist-items', {
    'playlistId': playlistId,
    'pageToken': ?pageToken,
  });

  Future<YoutubeMetadataPage> _get(
    String path,
    Map<String, String> parameters,
  ) async {
    if (!isConfigured) {
      throw const YoutubeApiException(503, 'provider_not_configured');
    }
    final uri = Uri.parse(
      '$baseUrl$path',
    ).replace(queryParameters: {...parameters, 'maxResults': '50'});
    final response = await _client.get(
      uri,
      headers: const {'accept': 'application/json'},
    );
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw YoutubeApiException(response.statusCode, 'invalid_response');
    }
    if (decoded is! Map<String, dynamic>) {
      throw YoutubeApiException(response.statusCode, 'invalid_response');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw YoutubeApiException(
        response.statusCode,
        decoded['error'] as String? ?? 'upstream_error',
      );
    }
    return YoutubeMetadataPage.fromJson(decoded);
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}
