// dart format off
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const _iosClientId = '774121900285-p10u9hkoefk9veptuc30q8jb6k6oji6e.apps.googleusercontent.com';
const _webClientId = '774121900285-hm7t4qkshv9g82rsaduqdg6tvied2u88.apps.googleusercontent.com';

class YoutubeChannelPanel extends StatefulWidget {
  const YoutubeChannelPanel({super.key});
  @override
  State<YoutubeChannelPanel> createState() => _State();
}

class _State extends State<YoutubeChannelPanel> {
  final _signIn = GoogleSignIn(
    clientId: (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)) ? _iosClientId : null,
    serverClientId: _webClientId,
    scopes: const ['https://www.googleapis.com/auth/youtube.readonly'],
  );
  bool _busy = false;
  String? _error;
  String? _channelTitle;
  List<Map<String, String>> _videos = const [];

  Future<Map<String, dynamic>> _get(String url, String token) async {
    final res = await http.get(Uri.parse(url), headers: {'Authorization': 'Bearer $token'});
    if (res.statusCode != 200) throw Exception('API ${res.statusCode}: ${res.body}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<void> _connect() async {
    setState(() { _busy = true; _error = null; });
    try {
      final account = await _signIn.signIn();
      if (account == null) { setState(() => _busy = false); return; }
      final token = (await account.authentication).accessToken;
      if (token == null) throw Exception('No access token');
      final channelJson = await _get('https://www.googleapis.com/youtube/v3/channels?part=snippet,contentDetails&mine=true', token);
      final items = channelJson['items'] as List<dynamic>? ?? const [];
      if (items.isEmpty) throw Exception('No YouTube channel on this account');
      final channel = items.first as Map<String, dynamic>;
      final title = (channel['snippet'] as Map<String, dynamic>)['title'] as String?;
      final uploads = ((channel['contentDetails'] as Map<String, dynamic>)['relatedPlaylists'] as Map<String, dynamic>)['uploads'] as String;
      final videosJson = await _get('https://www.googleapis.com/youtube/v3/playlistItems?part=snippet&maxResults=25&playlistId=$uploads', token);
      final videos = <Map<String, String>>[];
      for (final item in (videosJson['items'] as List<dynamic>? ?? const [])) {
        final snippet = (item as Map<String, dynamic>)['snippet'] as Map<String, dynamic>;
        videos.add({
          'id': (snippet['resourceId'] as Map<String, dynamic>)['videoId'] as String? ?? '',
          'title': snippet['title'] as String? ?? '',
        });
      }
      if (!mounted) return;
      setState(() { _channelTitle = title; _videos = videos; _busy = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _busy = false; _error = '$e'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('My YouTube channel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(_channelTitle == null ? 'Connect your Google account to list videos from your own channel.' : 'Connected: $_channelTitle'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _connect,
              icon: const Icon(Icons.link),
              label: Text(_busy ? 'Connecting...' : 'Connect channel'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            for (final video in _videos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.smart_display_outlined),
                title: Text(video['title'] ?? ''),
                subtitle: const Text('DSP NOT ROUTED'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => launchUrl(Uri.parse('https://www.youtube.com/watch?v=${video['id']}'), mode: LaunchMode.externalApplication),
              ),
          ],
        ),
      ),
    );
  }
}
