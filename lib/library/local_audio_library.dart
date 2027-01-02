import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'local_audio_storage_stub.dart'
    if (dart.library.io) 'local_audio_storage_io.dart'
    if (dart.library.html) 'local_audio_storage_web.dart';

import 'local_audio_storage_stub.dart'
    if (dart.library.io) 'local_audio_storage_io.dart'
    if (dart.library.html) 'local_audio_storage_web.dart'
    as platform;

class StoredAudioTrack {
  const StoredAudioTrack({
    required this.id,
    required this.name,
    required this.extension,
    required this.size,
    required this.storageName,
    required this.sha256,
    required this.importedAt,
  });

  final String id;
  final String name;
  final String extension;
  final int size;
  final String storageName;
  final String sha256;
  final DateTime importedAt;

  factory StoredAudioTrack.fromJson(Map<String, dynamic> json) =>
      StoredAudioTrack(
        id: json['id'] as String,
        name: json['name'] as String,
        extension: json['extension'] as String,
        size: json['size'] as int,
        storageName: json['storageName'] as String,
        sha256: json['sha256'] as String,
        importedAt: DateTime.parse(json['importedAt'] as String),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'extension': extension,
    'size': size,
    'storageName': storageName,
    'sha256': sha256,
    'importedAt': importedAt.toIso8601String(),
  };
}

/// Stores media bytes in private app storage and metadata only in preferences.
/// Web builds use IndexedDB; native builds use private app storage.
class LocalAudioLibrary {
  LocalAudioLibrary(this.preferences, {platform.LocalAudioStorage? storage})
    : _storage = storage ?? platform.createLocalAudioStorage();

  static const metadataKey = 'local_audio_library.v1';
  static const supportedExtensions = {'mp3', 'wav', 'ogg', 'flac'};

  final SharedPreferences preferences;
  final platform.LocalAudioStorage _storage;

  List<StoredAudioTrack> loadMetadata() {
    final raw = preferences.getString(metadataKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(StoredAudioTrack.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<StoredAudioTrack> importBytes(String fileName, Uint8List bytes) async {
    final separator = fileName.lastIndexOf('.');
    if (separator <= 0 || separator == fileName.length - 1) {
      throw const FormatException(
        'Choose a file with a supported audio extension.',
      );
    }
    final extension = fileName.substring(separator + 1).toLowerCase();
    if (!supportedExtensions.contains(extension)) {
      throw const FormatException('Only MP3, WAV, OGG and FLAC are supported.');
    }
    if (bytes.isEmpty) {
      throw const FormatException('Audio file is empty.');
    }

    final digest = sha256.convert(bytes).toString();
    final existing = loadMetadata().where((track) => track.sha256 == digest);
    if (existing.isNotEmpty) {
      final saved = existing.first;
      final storedBytes = await _storage.read(saved.storageName);
      if (storedBytes == null ||
          sha256.convert(storedBytes).toString() != digest) {
        await _storage.write(saved.storageName, bytes);
      }
      return saved;
    }

    final now = DateTime.now();
    final id = '${digest.substring(0, 16)}-${now.microsecondsSinceEpoch}';
    final storageName = '$id.$extension';
    await _storage.write(storageName, bytes);
    final track = StoredAudioTrack(
      id: id,
      name: fileName.substring(0, separator),
      extension: extension.toUpperCase(),
      size: bytes.length,
      storageName: storageName,
      sha256: digest,
      importedAt: now,
    );
    final all = [...loadMetadata(), track];
    try {
      await _saveMetadata(all);
    } catch (_) {
      await _storage.delete(storageName);
      rethrow;
    }
    return track;
  }

  Future<Uint8List?> read(StoredAudioTrack track) async {
    try {
      final bytes = await _storage.read(track.storageName);
      if (bytes == null || sha256.convert(bytes).toString() != track.sha256) {
        return null;
      }
      return bytes;
    } on Object {
      return null;
    }
  }

  Future<void> remove(String id) async {
    final current = loadMetadata();
    final matches = current.where((track) => track.id == id);
    if (matches.isEmpty) return;
    final target = matches.first;
    await _saveMetadata(current.where((track) => track.id != id).toList());
    await _storage.delete(target.storageName);
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    final tracks = loadMetadata().toList();
    if (oldIndex < 0 ||
        oldIndex >= tracks.length ||
        newIndex < 0 ||
        newIndex >= tracks.length) {
      return;
    }
    final item = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, item);
    await _saveMetadata(tracks);
  }

  Future<void> _saveMetadata(List<StoredAudioTrack> tracks) =>
      preferences.setString(
        metadataKey,
        jsonEncode(tracks.map((track) => track.toJson()).toList()),
      );
}
