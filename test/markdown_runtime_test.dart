import 'package:equalizer_pro/core/markdown/markdown_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EqMarkdownSanitizer', () {
    test('removes script and iframe content', () {
      final result = EqMarkdownSanitizer.sanitize(
        'before<script>alert(1)</script><iframe>bad</iframe>after',
      );
      expect(result, 'beforeafter');
    });

    test('removes unclosed active content and raw HTML attributes', () {
      expect(EqMarkdownSanitizer.sanitize('safe<script>alert(1)'), 'safe');
      expect(
        EqMarkdownSanitizer.sanitize('<img src=x onerror=alert(1)>visible'),
        'visible',
      );
    });

    test('preserves Markdown while enforcing the input limit', () {
      expect(EqMarkdownSanitizer.sanitize('**safe**'), '**safe**');
      expect(
        EqMarkdownSanitizer.sanitize(List.filled(100001, 'a').join()).length,
        EqMarkdownSanitizer.maxInputLength,
      );
    });

    test('allows only web and mail links', () {
      expect(
        EqMarkdownSanitizer.isAllowedLink('https://example.com/a'),
        isTrue,
      );
      expect(
        EqMarkdownSanitizer.isAllowedLink('http://example.com'),
        isTrue,
      );
      expect(
        EqMarkdownSanitizer.isAllowedLink('mailto:test@example.com'),
        isTrue,
      );
      expect(
        EqMarkdownSanitizer.isAllowedLink('javascript:alert(1)'),
        isFalse,
      );
      expect(
        EqMarkdownSanitizer.isAllowedLink('data:text/html,hi'),
        isFalse,
      );
      expect(
        EqMarkdownSanitizer.isAllowedLink('file:///etc/passwd'),
        isFalse,
      );
      expect(EqMarkdownSanitizer.isAllowedLink('//example.com'), isFalse);
    });
  });
}
