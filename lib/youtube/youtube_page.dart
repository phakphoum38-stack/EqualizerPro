import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../studio/studio_controller.dart';
import '../playlist/unified_playlist_panel.dart';
import 'youtube_link.dart';
import 'youtube_metadata_api.dart';
import 'youtube_playlist_store.dart';
import 'youtube_playback_controller.dart';
import 'youtube_channel_panel.dart';

class YoutubePage extends StatefulWidget {
  const YoutubePage({super.key});

  @override
  State<YoutubePage> createState() => _YoutubePageState();
}

class _YoutubePageState extends State<YoutubePage> {
  final _linkController = TextEditingController();
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  final _metadataApi = YoutubeMetadataApi();
  List<YoutubeVideoMetadata> _searchResults = const [];
  String? _searchNextPageToken;
  String? _searchError;
  bool _searching = false;
  bool _importing = false;

  List<YoutubePlaylist> _playlists = const [];
  String? _selectedId;
  String? _error;
  bool _loading = true;
  bool _opening = false;

  Future<YoutubePlaylistStore> get _store async =>
      YoutubePlaylistStore(await SharedPreferences.getInstance());

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _linkController.dispose();
    _nameController.dispose();
    _searchController.dispose();
    _metadataApi.close();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = await _store;
      var items = store.load();
      if (items.isEmpty) {
        items = await store.create('My YouTube Links');
      }
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _selectedId ??= items.first.id;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load playlists: $error';
      });
    }
  }

  YoutubePlaylist? get _selected {
    for (final item in _playlists) {
      if (item.id == _selectedId) return item;
    }
    return _playlists.isEmpty ? null : _playlists.first;
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (mounted) {
      _linkController.text = data?.text?.trim() ?? '';
    }
  }

  Future<void> _search({bool loadMore = false}) async {
    final query = _searchController.text.trim();
    if (!_metadataApi.isConfigured) {
      setState(() {
        _searchError =
            'Search is not configured. Set YOUTUBE_API_BASE_URL to your deployed metadata Worker URL.';
      });
      return;
    }
    if (query.length < 2) {
      setState(() {
        _searchError = 'Enter at least two characters to search.';
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
      if (!loadMore) {
        _searchResults = const [];
        _searchNextPageToken = null;
      }
    });
    try {
      final page = await _metadataApi.search(
        query,
        pageToken: loadMore ? _searchNextPageToken : null,
      );
      if (!mounted) return;
      setState(() {
        final seen = _searchResults.map((item) => item.videoId).toSet();
        _searchResults = [
          if (loadMore) ..._searchResults,
          ...page.items.where((item) => seen.add(item.videoId)),
        ];
        _searchNextPageToken = page.nextPageToken;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searchError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _playVideo(
    String videoId,
    String title,
    String channelTitle,
  ) async {
    final studio = context.read<StudioController>();
    if (studio.isPlaying) {
      await studio.togglePlayback();
    }
    if (!mounted) return;
    await context.read<YoutubePlaybackController>().playVideo(
      videoId: videoId,
      title: title,
      channelTitle: channelTitle,
    );
    studio.selectTab(0);
  }

  Future<void> _addSearchResult(YoutubeVideoMetadata video) async {
    final playlist = _selected;
    if (playlist == null) return;
    try {
      final items = await (await _store).add(
        playlist.id,
        video.watchUrl,
        title: video.title,
        channelTitle: video.channelTitle,
        thumbnailUrl: video.thumbnailUrl,
      );
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video added to your playlist.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save video: $error';
      });
    }
  }

  String? _playlistIdFromInput(String raw) {
    final value = raw.trim();
    bool isValid(String candidate) {
      return candidate.length >= 10 &&
          candidate.length <= 80 &&
          !RegExp(r'[^A-Za-z0-9_-]').hasMatch(candidate);
    }

    if (isValid(value)) return value;
    final normalized = value.contains('://') ? value : 'https://$value';
    final uri = Uri.tryParse(normalized);
    const allowedHosts = {
      'youtube.com',
      'www.youtube.com',
      'm.youtube.com',
      'music.youtube.com',
    };
    if (uri == null || !allowedHosts.contains(uri.host.toLowerCase())) {
      return null;
    }
    final playlistId = uri.queryParameters['list'];
    return playlistId != null && isValid(playlistId) ? playlistId : null;
  }

  Future<void> _importPlaylist() async {
    final playlist = _selected;
    final playlistId = _playlistIdFromInput(_linkController.text);
    if (playlist == null || playlistId == null) {
      setState(() {
        _error = 'Enter a valid YouTube playlist URL or ID.';
      });
      return;
    }
    if (!_metadataApi.isConfigured) {
      setState(() {
        _error = 'Playlist import is not configured. Set YOUTUBE_API_BASE_URL.';
      });
      return;
    }
    setState(() {
      _importing = true;
      _error = null;
    });
    var pageToken = '';
    var added = 0;
    final seenTokens = <String>{};
    try {
      do {
        final page = await _metadataApi.playlistItems(
          playlistId,
          pageToken: pageToken.isEmpty ? null : pageToken,
        );
        for (final video in page.items) {
          final current = (await _store).load().firstWhere(
            (item) => item.id == playlist.id,
            orElse: () => playlist,
          );
          final exists = current.entries.any(
            (entry) => entry.videoId == video.videoId,
          );
          await (await _store).add(
            playlist.id,
            video.watchUrl,
            title: video.title,
            channelTitle: video.channelTitle,
            thumbnailUrl: video.thumbnailUrl,
          );
          if (!exists) added++;
        }
        pageToken = page.nextPageToken ?? '';
        if (pageToken.isNotEmpty && !seenTokens.add(pageToken)) {
          throw const FormatException('Repeated YouTube page token.');
        }
      } while (pageToken.isNotEmpty);
      final items = (await _store).load();
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _linkController.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $added new video links.')),
      );
    } catch (error) {
      final items = (await _store).load();
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _error = added > 0
            ? 'Imported $added links; later pages failed: $error'
            : 'Playlist import failed: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<void> _add() async {
    final link = YoutubeLink.tryParse(_linkController.text);
    final playlist = _selected;
    if (link == null || playlist == null) {
      setState(() {
        _error = 'Enter a valid YouTube video or Shorts link.';
      });
      return;
    }
    try {
      final items = await (await _store).add(playlist.id, link.canonicalUrl);
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _linkController.clear();
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('YouTube link saved to playlist.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save link: $error';
      });
    }
  }

  Future<void> _create() async {
    _nameController.clear();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create playlist'),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Playlist name'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _nameController.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    try {
      final items = await (await _store).create(name);
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _selectedId = items.last.id;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
      });
    }
  }

  Future<void> _rename(YoutubePlaylist playlist) async {
    _nameController.text = playlist.name;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename playlist'),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Playlist name'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _nameController.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    try {
      final items = await (await _store).rename(playlist.id, name);
      if (!mounted) return;
      setState(() {
        _playlists = items;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
      });
    }
  }

  Future<void> _delete(YoutubePlaylist playlist) async {
    if (_playlists.length <= 1) {
      setState(() {
        _error = 'Keep at least one playlist.';
      });
      return;
    }
    final items = await (await _store).delete(playlist.id);
    if (!mounted) return;
    setState(() {
      _playlists = items;
      if (_selectedId == playlist.id) {
        _selectedId = items.first.id;
      }
    });
  }

  Future<void> _remove(
    YoutubePlaylist playlist,
    YoutubePlaylistEntry entry,
  ) async {
    final items = await (await _store).remove(playlist.id, entry.id);
    if (!mounted) return;
    setState(() {
      _playlists = items;
    });
  }

  Future<void> _open(String value) async {
    final uri = Uri.tryParse(value);
    const allowedHosts = {
      'youtube.com',
      'www.youtube.com',
      'music.youtube.com',
      'youtu.be',
    };
    if (uri == null ||
        uri.scheme != 'https' ||
        !allowedHosts.contains(uri.host)) {
      return;
    }
    setState(() {
      _opening = true;
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        setState(() {
          _error = 'Could not open YouTube.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not open YouTube: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlist = _selected;
    final audioEnabled = context.watch<StudioController>().audioEnabled;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YouTube playlists',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Search and save YouTube video links, then play them with the official embedded player. '
                  'These are links, not downloaded audio files.',
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _open('https://www.youtube.com/'),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open YouTube'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _open('https://music.youtube.com/'),
                      icon: const Icon(Icons.music_note),
                      label: const Text('YouTube Music'),
                    ),
                    FilledButton.icon(
                      onPressed: _create,
                      icon: const Icon(Icons.playlist_add),
                      label: const Text('New playlist'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const YoutubeChannelPanel(),
          const SizedBox(height: 14),
          const UnifiedPlaylistPanel(),
          const SizedBox(height: 14),
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Search YouTube',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('youtube-search-field'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Song, artist or video title',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _search(),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('youtube-search-button'),
                  onPressed: _searching ? null : _search,
                  icon: const Icon(Icons.search),
                  label: const Text('Search videos'),
                ),
                if (_searchError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _searchError!,
                      style: const TextStyle(color: Colors.orangeAccent),
                    ),
                  ),
                if (_searching)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                for (final video in _searchResults)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: video.thumbnailUrl == null
                        ? const Icon(Icons.ondemand_video)
                        : Image.network(
                            video.thumbnailUrl!,
                            width: 88,
                            height: 50,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.ondemand_video),
                          ),
                    title: Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(video.channelTitle),
                    onTap: () => _playVideo(
                      video.videoId,
                      video.title,
                      video.channelTitle,
                    ),
                    trailing: IconButton(
                      tooltip: 'Add to playlist',
                      onPressed: () => _addSearchResult(video),
                      icon: const Icon(Icons.playlist_add),
                    ),
                  ),
                if (_searchNextPageToken != null)
                  OutlinedButton(
                    onPressed: _searching
                        ? null
                        : () => _search(loadMore: true),
                    child: const Text('Load more results'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Add a YouTube link',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedId,
                  decoration: const InputDecoration(
                    labelText: 'Save to playlist',
                  ),
                  items: [
                    for (final item in _playlists)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedId = value;
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('youtube-link-field'),
                  controller: _linkController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: 'https://youtu.be/…',
                    prefixIcon: const Icon(Icons.link),
                    errorText: _error,
                  ),
                  onSubmitted: (_) => _add(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('youtube-load-button'),
                        onPressed: _loading ? null : _add,
                        icon: const Icon(Icons.playlist_add),
                        label: const Text('Add to playlist'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: 'Paste link',
                      onPressed: _paste,
                      icon: const Icon(Icons.content_paste),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loading || _importing ? null : _importPlaylist,
            icon: _importing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.playlist_add_check),
            label: Text(
              _importing ? 'Importing playlist…' : 'Import YouTube playlist',
            ),
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (playlist != null)
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          playlist.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text('${playlist.entries.length} links'),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'rename') _rename(playlist);
                          if (value == 'delete') _delete(playlist);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename playlist'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete playlist'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(),
                  if (playlist.entries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text('No links yet. Paste a YouTube URL above.'),
                    )
                  else
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: playlist.entries.length,
                      onReorderItem: (oldIndex, newIndex) async {
                        final items = await (await _store).reorder(
                          playlist.id,
                          oldIndex,
                          newIndex,
                        );
                        if (!mounted) return;
                        setState(() {
                          _playlists = items;
                        });
                      },
                      itemBuilder: (context, index) {
                        final entry = playlist.entries[index];
                        return Material(
                          key: ValueKey(entry.id),
                          color: Colors.transparent,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.drag_handle),
                            title: Text(
                              entry.title ?? 'YouTube · ${entry.videoId}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              entry.channelTitle ??
                                  'Official embedded playback · EQ not applied',
                            ),
                            onTap: _opening
                                ? null
                                : () => _playVideo(
                                    entry.videoId,
                                    entry.title ?? 'YouTube video',
                                    entry.channelTitle ?? 'YouTube',
                                  ),
                            trailing: IconButton(
                              tooltip: 'Remove link',
                              onPressed: () => _remove(playlist, entry),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          const _Panel(
            child: Text(
              'EqualizerPro DSP processes supported local/imported audio. '
              'YouTube videos use the official foreground embedded player and are not routed through DSP. '
              'YouTube Premium offline downloads cannot be exported as MP3.',
            ),
          ),
          if (!audioEnabled)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Audio playback is disabled in this runtime.'),
            ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xE611161E),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: child,
    );
  }
}
