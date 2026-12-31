import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AiProviderException implements Exception {
  const AiProviderException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract interface class AiProvider {
  Future<String> complete(String prompt);
}

/// Calls only the project-owned backend proxy. Provider API keys must remain
/// server-side and must never be supplied by the Flutter client.
class AiProviderConfig {
  const AiProviderConfig({
    required this.endpoint,
    required this.model,
    this.timeout = const Duration(seconds: 25),
  });

  final Uri endpoint;
  final String model;
  final Duration timeout;

  factory AiProviderConfig.fromEnvironment() {
    const endpoint = String.fromEnvironment('EQUALIZER_AI_PROXY_URL');
    const model = String.fromEnvironment(
      'EQUALIZER_AI_MODEL',
      defaultValue: 'default',
    );
    if (endpoint.isEmpty) {
      throw const AiProviderException('AI assistant is not configured.');
    }
    final uri = Uri.tryParse(endpoint);
    final localHttp =
        uri != null &&
        uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
    if (uri == null ||
        uri.host.isEmpty ||
        !(uri.scheme == 'https' || localHttp) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.hasQuery) {
      throw const AiProviderException(
        'AI proxy URL must use HTTPS (localhost HTTP is allowed for development).',
      );
    }
    if (model.trim().isEmpty) {
      throw const AiProviderException('AI model name is missing.');
    }
    return AiProviderConfig(endpoint: uri, model: model);
  }
}

class HttpAiProvider implements AiProvider {
  HttpAiProvider({required this.config, http.Client? client})
    : _client = client ?? http.Client();

  final AiProviderConfig config;
  final http.Client _client;

  @override
  Future<String> complete(String prompt) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      throw const AiProviderException('Enter a question first.');
    }
    try {
      final response = await _client
          .post(
            config.endpoint,
            headers: const {
              'content-type': 'application/json',
              'accept': 'application/json',
            },
            body: jsonEncode({'model': config.model, 'input': cleanPrompt}),
          )
          .timeout(config.timeout);
      if (response.statusCode == 429) {
        throw const AiProviderException(
          'AI service is rate limited. Try again later.',
          statusCode: 429,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiProviderException(
          'AI service returned an error.',
          statusCode: response.statusCode,
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['output'] is! String) {
        throw const AiProviderException(
          'AI service returned an invalid response.',
        );
      }
      final output = (decoded['output'] as String).trim();
      if (output.isEmpty) {
        throw const AiProviderException(
          'AI service returned an empty response.',
        );
      }
      return output;
    } on TimeoutException {
      throw const AiProviderException('AI request timed out. Please retry.');
    } on AiProviderException {
      rethrow;
    } on FormatException {
      throw const AiProviderException('AI service returned invalid JSON.');
    } catch (_) {
      throw const AiProviderException(
        'AI service is unavailable. Check your connection.',
      );
    }
  }

  void close() => _client.close();
}
