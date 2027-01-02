import 'dart:typed_data';

abstract class LocalAudioStorage {
  Future<void> write(String name, Uint8List bytes);
  Future<Uint8List?> read(String name);
  Future<void> delete(String name);
}

LocalAudioStorage createLocalAudioStorage() => _UnsupportedStorage();

class _UnsupportedStorage implements LocalAudioStorage {
  @override
  Future<void> write(String name, Uint8List bytes) => Future.error(
    UnsupportedError(
      'Persistent browser audio storage requires the IndexedDB adapter.',
    ),
  );
  @override
  Future<Uint8List?> read(String name) async => null;
  @override
  Future<void> delete(String name) async {}
}
