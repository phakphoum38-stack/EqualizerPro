import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../library/local_audio_library.dart';
import '../youtube/youtube_link.dart';

enum PlaylistSource { localAudio, youtubeLink }

class UnifiedPlaylistEntry {
  const UnifiedPlaylistEntry({
    required this.id,
    required this.source,
    required this.sourceId,
    required this.label,
    this.url,
    this.isFavorite = false,
  });

  final String id;
  final PlaylistSource source;
  final String sourceId;
  final String label;
  final String? url;
  final bool isFavorite;

  UnifiedPlaylistEntry copyWith({bool? isFavorite}) => UnifiedPlaylistEntry(
    id: id,
    source: source,
    sourceId: sourceId,
    label: label,
    url: url,
    isFavorite: isFavorite ?? this.isFavorite,
  );

  factory UnifiedPlaylistEntry.fromJson(Map<String, dynamic> json) {
    final source = PlaylistSource.values.byName(json['source'] as String);
    final sourceId = json['sourceId'] as String;
    final label = json['label'] as String;
    final url = json['url'] as String?;
    if (source == PlaylistSource.youtubeLink) {
      final link = YoutubeLink.tryParse(url ?? '');
      if (link == null || link.videoId != sourceId) {
        throw const FormatException('Invalid YouTube playlist entry.');
      }
      return UnifiedPlaylistEntry(
        id: json['id'] as String,
        source: source,
        sourceId: link.videoId,
        label: label,
        url: link.canonicalUrl,
        isFavorite: json['isFavorite'] as bool? ?? false,
      );
    }
    if (sourceId.trim().isEmpty || url != null) {
      throw const FormatException('Invalid local audio playlist entry.');
    }
    return UnifiedPlaylistEntry(
      id: json['id'] as String,
      source: source,
      sourceId: sourceId,
      label: label,
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'source': source.name,
    'sourceId': sourceId,
    'label': label,
    if (url != null) 'url': url,
    'isFavorite': isFavorite,
  };
}

class UnifiedPlaylist {
  const UnifiedPlaylist({
    required this.id,
    required this.name,
    required this.entries,
  });

  final String id;
  final String name;
  final List<UnifiedPlaylistEntry> entries;

  UnifiedPlaylist copyWith({
    String? name,
    List<UnifiedPlaylistEntry>? entries,
  }) => UnifiedPlaylist(
    id: id,
    name: name ?? this.name,
    entries: entries ?? this.entries,
  );

  factory UnifiedPlaylist.fromJson(Map<String, dynamic> json) =>
      UnifiedPlaylist(
        id: json['id'] as String,
        name: json['name'] as String,
        entries: (json['entries'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(UnifiedPlaylistEntry.fromJson)
            .toList(growable: false),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

/// Stores references to local audio and YouTube URLs, never media bytes.
class UnifiedPlaylistStore {
  UnifiedPlaylistStore(this._preferences, this._audioLibrary);

  static const storageKey = 'unified.playlists.v1';

  final SharedPreferences _preferences;
  final LocalAudioLibrary _audioLibrary;

  List<UnifiedPlaylist> load() {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(UnifiedPlaylist.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    } on ArgumentError {
      return const [];
    }
  }

  Future<List<UnifiedPlaylist>> create(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError.value(name, 'name');
    final current = load().toList();
    if (current.any((p) => p.name.toLowerCase() == clean.toLowerCase())) {
      throw StateError('A playlist with this name already exists.');
    }
    current.add(
      UnifiedPlaylist(
        id: 'unified-${DateTime.now().microsecondsSinceEpoch}',
        name: clean,
        entries: const [],
      ),
    );
    await _save(current);
    return current;
  }

  Future<List<UnifiedPlaylist>> rename(String playlistId, String name) async {
    final clean = name.trim();
    if (clean.isEmpty) throw ArgumentError.value(name, 'name');
    final current = load();
    if (current.any(
      (p) => p.id != playlistId && p.name.toLowerCase() == clean.toLowerCase(),
    )) {
      throw StateError('A playlist with this name already exists.');
    }
    final updated = current
        .map((p) => p.id == playlistId ? p.copyWith(name: clean) : p)
        .toList();
    if (!current.any((p) => p.id == playlistId)) {
      throw StateError('Playlist not found.');
    }
    await _save(updated);
    return updated;
  }

  Future<List<UnifiedPlaylist>> delete(String playlistId) async {
    final current = load();
    final updated = current.where((p) => p.id != playlistId).toList();
    await _save(updated);
    return updated;
  }

  Future<List<UnifiedPlaylist>> addLocal(
    String playlistId,
    String audioTrackId,
  ) async {
    final track = _audioLibrary.loadMetadata().where(
      (t) => t.id == audioTrackId,
    );
    if (track.isEmpty) throw StateError('Local audio track no longer exists.');
    return _add(
      playlistId,
      UnifiedPlaylistEntry(
        id: 'local-$audioTrackId',
        source: PlaylistSource.localAudio,
        sourceId: audioTrackId,
        label: track.first.name,
      ),
    );
  }

  Future<List<UnifiedPlaylist>> addYoutube(
    String playlistId,
    String rawUrl,
  ) async {
    final link = YoutubeLink.tryParse(rawUrl);
    if (link == null) throw const FormatException('Invalid YouTube URL.');
    return _add(
      playlistId,
      UnifiedPlaylistEntry(
        id: 'youtube-${link.videoId}',
        source: PlaylistSource.youtubeLink,
        sourceId: link.videoId,
        label: 'YouTube · ${link.videoId}',
        url: link.canonicalUrl,
      ),
    );
  }

  Future<List<UnifiedPlaylist>> _add(
    String playlistId,
    UnifiedPlaylistEntry entry,
  ) async {
    final current = load();
    final updated = current.map((playlist) {
      if (playlist.id != playlistId ||
          playlist.entries.any((e) => e.id == entry.id)) {
        return playlist;
      }
      return playlist.copyWith(entries: [...playlist.entries, entry]);
    }).toList();
    if (!current.any((p) => p.id == playlistId)) {
      throw StateError('Playlist not found.');
    }
    await _save(updated);
    return updated;
  }

  Future<List<UnifiedPlaylist>> remove(
    String playlistId,
    String entryId,
  ) async {
    final current = load();
    final updated = current
        .map(
          (p) => p.id != playlistId
              ? p
              : p.copyWith(
                  entries: p.entries.where((e) => e.id != entryId).toList(),
                ),
        )
        .toList();
    await _save(updated);
    return updated;
  }

  Future<List<UnifiedPlaylist>> toggleFavorite(
    String playlistId,
    String entryId,
  ) async {
    final current = load();
    var found = false;
    final updated = current.map((playlist) {
      if (playlist.id != playlistId) return playlist;
      return playlist.copyWith(
        entries: playlist.entries.map((entry) {
          if (entry.id != entryId) return entry;
          found = true;
          return entry.copyWith(isFavorite: !entry.isFavorite);
        }).toList(),
      );
    }).toList();
    if (!current.any((playlist) => playlist.id == playlistId) || !found) {
      throw StateError('Playlist entry not found.');
    }
    await _save(updated);
    return updated;
  }

  Future<List<UnifiedPlaylist>> reorder(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final current = load();
    final updated = current.map((p) {
      if (p.id != playlistId ||
          oldIndex < 0 ||
          oldIndex >= p.entries.length ||
          newIndex < 0 ||
          newIndex >= p.entries.length) {
        return p;
      }
      final entries = p.entries.toList();
      final entry = entries.removeAt(oldIndex);
      entries.insert(newIndex, entry);
      return p.copyWith(entries: entries);
    }).toList();
    await _save(updated);
    return updated;
  }

  Future<void> _save(List<UnifiedPlaylist> playlists) => _preferences.setString(
    storageKey,
    jsonEncode(playlists.map((p) => p.toJson()).toList()),
  );
}
