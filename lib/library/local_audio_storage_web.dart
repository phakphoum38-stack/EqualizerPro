// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:indexed_db/indexed_db.dart' as idb;

abstract class LocalAudioStorage {
  Future<void> write(String name, Uint8List bytes);
  Future<Uint8List?> read(String name);
  Future<void> delete(String name);
}

LocalAudioStorage createLocalAudioStorage() => IndexedDbAudioStorage();

class IndexedDbAudioStorage implements LocalAudioStorage {
  static const _databaseName = 'equalizer_pro_audio_library';
  static const _storeName = 'audio';

  Future<idb.Database> _open() {
    final factory = idb.IdbFactory();
    return factory.open(
      _databaseName,
      version: 1,
      onUpgradeNeeded: (event) {
        event.target.database.createObjectStore(_storeName);
      },
    );
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final database = await _open();
    try {
      final transaction = database.transactionList([_storeName], 'readwrite');
      transaction.objectStore(_storeName).put(bytes.toList().jsify(), name);
      await transaction.completed;
    } finally {
      database.close();
    }
  }

  @override
  Future<Uint8List?> read(String name) async {
    final database = await _open();
    try {
      final transaction = database.transactionList([_storeName], 'readonly');
      final value = await transaction.objectStore(_storeName).getObject(name);
      await transaction.completed;
      if (value == null) return null;
      final decoded = (value as JSObject).dartify();
      if (decoded is List) {
        return Uint8List.fromList(decoded.cast<int>());
      }
      throw StateError('Unexpected IndexedDB audio payload type.');
    } finally {
      database.close();
    }
  }

  @override
  Future<void> delete(String name) async {
    final database = await _open();
    try {
      final transaction = database.transactionList([_storeName], 'readwrite');
      transaction.objectStore(_storeName).delete(name);
      await transaction.completed;
    } finally {
      database.close();
    }
  }
}
