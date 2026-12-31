import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

class EqMarkdownSanitizer {
  static const maxInputLength = 100000;

  static String sanitize(String raw) {
    var text = raw.length > maxInputLength
        ? raw.substring(0, maxInputLength)
        : raw;

    // Remove active-content blocks, including malformed or unclosed elements.
    text = text.replaceAll(
      RegExp(
        r'<\s*(script|style|iframe|object|embed|svg|math)\b[^>]*>[\s\S]*?(?:<\s*/\s*\1\s*>|$)',
        caseSensitive: false,
      ),
      '',
    );

    // Raw HTML is not part of this Markdown feature. Strip remaining tags so
    // event-handler attributes and malformed HTML cannot reach the renderer.
    return text.replaceAll(RegExp(r'<[^>]*>'), '');
  }

  static bool isAllowedLink(String href) {
    final value = href.trim();
    if (value.isEmpty || RegExp(r'[\u0000-\u0020\u007f]').hasMatch(value)) {
      return false;
    }
    final uri = Uri.tryParse(value);
    if (uri == null || uri.userInfo.isNotEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https' || scheme == 'http') return uri.host.isNotEmpty;
    return scheme == 'mailto' && uri.path.isNotEmpty;
  }

  static bool isAllowedImage(String source) {
    final value = source.trim();
    if (value.isEmpty || RegExp(r'[\u0000-\u0020\u007f]').hasMatch(value)) {
      return false;
    }
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }
}

class EqMarkdownViewer extends StatelessWidget {
  final String data;
  const EqMarkdownViewer({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: EqMarkdownSanitizer.sanitize(data),
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        h1: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: Color(0xFFC8FF3D),
        ),
        h2: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        p: const TextStyle(height: 1.6, color: Colors.white, fontSize: 14.5),
        code: const TextStyle(
          fontFamily: 'monospace',
          backgroundColor: Color(0xFF1E1E1E),
        ),
        codeblockDecoration: BoxDecoration(
          color: const Color(0xFF1A1F2A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF2B333F)),
        ),
        codeblockPadding: const EdgeInsets.all(14),
      ),
      onTapLink: (text, href, title) async {
        if (href == null || !EqMarkdownSanitizer.isAllowedLink(href)) return;
        final uri = Uri.parse(href.trim());
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      imageBuilder: (uri, title, alt) {
        final url = uri.toString();
        if (!EqMarkdownSanitizer.isAllowedImage(url)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CachedNetworkImage(
              imageUrl: url,
              placeholder: (context, url) => const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorWidget: (context, url, error) =>
                  const Icon(Icons.broken_image),
            ),
          ),
        );
      },
    );
  }
}
