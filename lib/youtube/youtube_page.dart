import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../studio/studio_controller.dart';
import '../playlist/unified_playlist_panel.dart';
import 'youtube_link.dart';
import 'youtube_playlist_store.dart';
import 'youtube_video_player_page.dart';

class YoutubePage extends StatefulWidget {
  const YoutubePage({super.key});

  @override
  State<YoutubePage> createState() => _YoutubePageState();
}

class _YoutubePageState extends State<YoutubePage> {
  final _linkController = TextEditingController();
  final _nameController = TextEditingController();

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
                  'Save YouTube links and open them in the official YouTube app. '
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
          const UnifiedPlaylistPanel(),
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
                            title: Text('YouTube · ${entry.videoId}'),
                            subtitle: const Text(
                              'External playback · EQ not applied',
                            ),
                            onTap: _opening
                                ? null
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => YoutubeVideoPlayerPage(
                                          videoId: entry.videoId,
                                        ),
                                      ),
                                    );
                                  },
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
              'EqualizerPro DSP processes imported local audio only. '
              'YouTube playback remains in the official YouTube app. '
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
