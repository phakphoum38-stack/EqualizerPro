import 'dart:convert';

import 'package:http/http.dart' as http;

class GitHubApiService {
  GitHubApiService({
    required this.token,
    this.owner = 'phakphum12345',
    this.repo = 'EqualizerPro-player',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String token;
  final String owner;
  final String repo;
  final http.Client _client;

  Map<String, String> get headers => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/vnd.github+json',
  };

  Future<List<Map<String, dynamic>>> listPullRequests() async {
    final url = Uri.https('api.github.com', '/repos/$owner/$repo/pulls', {
      'state': 'open',
      'per_page': '50',
    });
    final response = await _client.get(url, headers: headers);
    if (response.statusCode != 200) return [];
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(
          (pr) => {
            'number': pr['number'],
            'title': pr['title'],
            'branch': (pr['head'] as Map?)?['ref'],
            'base': (pr['base'] as Map?)?['ref'],
          },
        )
        .toList();
  }

  void close() => _client.close();
}
