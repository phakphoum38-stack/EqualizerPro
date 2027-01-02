import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

abstract class LocalAudioStorage {
  Future<void> write(String name, Uint8List bytes);
  Future<Uint8List?> read(String name);
  Future<void> delete(String name);
}

LocalAudioStorage createLocalAudioStorage() => _PrivateDirectoryStorage();

class _PrivateDirectoryStorage implements LocalAudioStorage {
  Future<Directory> _directory() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory('${root.path}/audio-library');
    if (!await directory.exists()) await directory.create(recursive: true);
    return directory;
  }

  Future<File> _file(String name) async {
    if (name.isEmpty ||
        name.contains('/') ||
        name.contains(String.fromCharCode(92)) ||
        name.contains('..')) {
      throw ArgumentError.value(name, 'name');
    }
    final directory = await _directory();
    return File('${directory.path}/$name');
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final file = await _file(name);
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List?> read(String name) async {
    final file = await _file(name);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  @override
  Future<void> delete(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }
}
