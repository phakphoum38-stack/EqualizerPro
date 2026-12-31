import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/github/github_api_service.dart';

class GithubAiWriterPage extends StatefulWidget {
  const GithubAiWriterPage({super.key});

  @override
  State<GithubAiWriterPage> createState() => _GithubAiWriterPageState();
}

class _GithubAiWriterPageState extends State<GithubAiWriterPage> {
  final _tokenController = TextEditingController();
  List<Map<String, dynamic>> _pullRequests = const [];
  bool _loading = false;
  String? _message;

  @override
  void dispose() {
    _tokenController.clear();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _loadPullRequests() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() {
        _message = 'Enter a GitHub token to load open Pull Requests.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });

    final service = GitHubApiService(token: token);
    try {
      final requests = await service.listPullRequests();
      if (!mounted) return;
      setState(() {
        _pullRequests = requests;
        _message = requests.isEmpty
            ? 'No open Pull Requests were returned. Check the token and repository access.'
            : 'Loaded ${requests.length} open Pull Requests. This workspace is read-only.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Could not load Pull Requests. Check your connection and token.';
      });
    } finally {
      service.close();
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080B11),
      appBar: AppBar(
        title: const Text('GitHub PR Workspace'),
        backgroundColor: const Color(0xFF111720),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Read-only access',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Loads open Pull Requests from phakphum12345/EqualizerPro-player. '
            'This screen cannot create commits, edit files, or push changes. '
            'The token stays in memory and is cleared when you leave this screen.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _tokenController,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'GitHub token',
              suffixIcon: IconButton(
                tooltip: 'Load Pull Requests',
                onPressed: _loading ? null : _loadPullRequests,
                icon: const Icon(Icons.download),
              ),
              filled: true,
              fillColor: const Color(0xFF111720),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (_) => _loadPullRequests(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _loadPullRequests,
            icon: const Icon(Icons.refresh),
            label: const Text('Load open Pull Requests'),
          ),
          if (_loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!),
          ],
          const SizedBox(height: 12),
          for (final request in _pullRequests)
            Card(
              color: const Color(0xFF111720),
              child: ListTile(
                title: Text(
                  'PR #${request['number']}: ${request['title']}',
                ),
                subtitle: Text(
                  '${request['branch']} → ${request['base']}',
                ),
                trailing: const Icon(Icons.open_in_new),
                onTap: () async {
                  final number = request['number'];
                  if (number is int) {
                    final uri = Uri.https(
                      'github.com',
                      '/phakphum12345/EqualizerPro-player/pull/$number',
                    );
                    await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
