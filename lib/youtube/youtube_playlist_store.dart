import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'youtube_link.dart';

class YoutubePlaylistEntry {
  const YoutubePlaylistEntry({
    required this.id,
    required this.videoId,
    required this.url,
    required this.addedAt,
    this.title,
    this.channelTitle,
    this.thumbnailUrl,
  });

  final String id;
  final String videoId;
  final String url;
  final DateTime addedAt;
  final String? title;
  final String? channelTitle;
  final String? thumbnailUrl;

  factory YoutubePlaylistEntry.fromJson(Map<String, dynamic> json) {
    final link = YoutubeLink.tryParse(json['url'] as String? ?? '');
    if (link == null) {
      throw const FormatException('Invalid YouTube URL');
    }
    return YoutubePlaylistEntry(
      id: json['id'] as String? ?? link.videoId,
      videoId: link.videoId,
      url: link.canonicalUrl,
      addedAt:
          DateTime.tryParse(json['addedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      title: json['title'] as String?,
      channelTitle: json['channelTitle'] as String?,
      thumbnailUrl: json['thumbnailUrl'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'videoId': videoId,
    'url': url,
    'addedAt': addedAt.toIso8601String(),
    if (title != null) 'title': title,
    if (channelTitle != null) 'channelTitle': channelTitle,
    if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
  };
}

class YoutubePlaylist {
  const YoutubePlaylist({
    required this.id,
    required this.name,
    required this.entries,
  });

  final String id;
  final String name;
  final List<YoutubePlaylistEntry> entries;

  YoutubePlaylist copyWith({
    String? name,
    List<YoutubePlaylistEntry>? entries,
  }) {
    return YoutubePlaylist(
      id: id,
      name: name ?? this.name,
      entries: entries ?? this.entries,
    );
  }

  factory YoutubePlaylist.fromJson(Map<String, dynamic> json) =>
      YoutubePlaylist(
        id: json['id'] as String,
        name: json['name'] as String,
        entries: (json['entries'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(YoutubePlaylistEntry.fromJson)
            .toList(growable: false),
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

/// Stores YouTube links and metadata only. It never downloads or caches media.
class YoutubePlaylistStore {
  YoutubePlaylistStore(this._preferences);

  static const storageKey = 'youtube.playlists.v1';

  final SharedPreferences _preferences;

  List<YoutubePlaylist> load() {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(YoutubePlaylist.fromJson)
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  Future<List<YoutubePlaylist>> create(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name');
    }
    final playlists = load().toList();
    if (playlists.any(
      (item) => item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw StateError('A playlist with this name already exists.');
    }
    final id = 'playlist-${DateTime.now().microsecondsSinceEpoch}';
    playlists.add(YoutubePlaylist(id: id, name: cleanName, entries: const []));
    await _save(playlists);
    return playlists;
  }

  Future<List<YoutubePlaylist>> rename(String id, String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name');
    }
    final current = load();
    if (current.any(
      (item) =>
          item.id != id && item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw StateError('A playlist with this name already exists.');
    }
    final playlists = current
        .map((item) => item.id == id ? item.copyWith(name: cleanName) : item)
        .toList();
    await _save(playlists);
    return playlists;
  }

  Future<List<YoutubePlaylist>> delete(String id) async {
    final playlists = load().where((item) => item.id != id).toList();
    await _save(playlists);
    return playlists;
  }

  Future<List<YoutubePlaylist>> add(
    String playlistId,
    String rawUrl, {
    String? title,
    String? channelTitle,
    String? thumbnailUrl,
  }) async {
    final link = YoutubeLink.tryParse(rawUrl);
    if (link == null) {
      throw const FormatException('Invalid YouTube URL');
    }
    final playlists = load().map((playlist) {
      if (playlist.id != playlistId ||
          playlist.entries.any((entry) => entry.videoId == link.videoId)) {
        return playlist;
      }
      final entry = YoutubePlaylistEntry(
        id: '${link.videoId}-${DateTime.now().microsecondsSinceEpoch}',
        videoId: link.videoId,
        url: link.canonicalUrl,
        addedAt: DateTime.now(),
        title: title,
        channelTitle: channelTitle,
        thumbnailUrl: thumbnailUrl,
      );
      return playlist.copyWith(entries: [...playlist.entries, entry]);
    }).toList();
    await _save(playlists);
    return playlists;
  }

  Future<List<YoutubePlaylist>> remove(
    String playlistId,
    String entryId,
  ) async {
    final playlists = load()
        .map(
          (playlist) => playlist.id != playlistId
              ? playlist
              : playlist.copyWith(
                  entries: playlist.entries
                      .where((entry) => entry.id != entryId)
                      .toList(),
                ),
        )
        .toList();
    await _save(playlists);
    return playlists;
  }

  Future<List<YoutubePlaylist>> reorder(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final playlists = load().map((playlist) {
      if (playlist.id != playlistId ||
          oldIndex < 0 ||
          oldIndex >= playlist.entries.length ||
          newIndex < 0 ||
          newIndex >= playlist.entries.length) {
        return playlist;
      }
      final entries = playlist.entries.toList();
      final entry = entries.removeAt(oldIndex);
      entries.insert(newIndex, entry);
      return playlist.copyWith(entries: entries);
    }).toList();
    await _save(playlists);
    return playlists;
  }

  Future<void> _save(List<YoutubePlaylist> playlists) => _preferences.setString(
    storageKey,
    jsonEncode(playlists.map((playlist) => playlist.toJson()).toList()),
  );
}
