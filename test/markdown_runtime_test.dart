import 'package:equalizer_pro/core/markdown/markdown_runtime.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EqMarkdownSanitizer', () {
    test('removes active script, iframe and form blocks', () {
      final result = EqMarkdownSanitizer.sanitize(
        'safe<script>alert(1)</script>'
        '<iframe src="https://evil.example"></iframe>'
        '<form action="https://evil.example"></form>end',
      );
      expect(result, 'safeend');
    });

    test('limits excessively large markdown input', () {
      final result = EqMarkdownSanitizer.sanitize('x' * 150001);
      expect(result.length, 150000);
    });
  });
}
