@TestOn('browser')
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:equalizer_pro/library/local_audio_storage_web.dart';

void main() {
  test('IndexedDB stores, restores and removes binary audio bytes', () async {
    final storage = IndexedDbAudioStorage();
    final name = 'test-${DateTime.now().microsecondsSinceEpoch}.wav';
    final bytes = Uint8List.fromList([0, 1, 2, 127, 128, 255]);

    await storage.write(name, bytes);
    expect(await storage.read(name), bytes);

    await storage.delete(name);
    expect(await storage.read(name), isNull);
  });
}
