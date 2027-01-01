import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../library/local_audio_library.dart';
import '../studio/studio_controller.dart';
import 'unified_playlist_store.dart';

/// A single ordered queue for local audio references and YouTube URLs.
class UnifiedPlaylistPanel extends StatefulWidget {
  const UnifiedPlaylistPanel({super.key});

  @override
  State<UnifiedPlaylistPanel> createState() => _UnifiedPlaylistPanelState();
}

class _UnifiedPlaylistPanelState extends State<UnifiedPlaylistPanel> {
  final _youtubeController = TextEditingController();
  UnifiedPlaylistStore? _store;
  List<UnifiedPlaylist> _playlists = const [];
  String? _selectedPlaylistId;
  String? _selectedAudioId;
  String? _error;
  bool _loading = true;

  UnifiedPlaylist? get _selected {
    for (final playlist in _playlists) {
      if (playlist.id == _selectedPlaylistId) return playlist;
    }
    return _playlists.isEmpty ? null : _playlists.first;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _youtubeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final library = LocalAudioLibrary(preferences);
      final store = UnifiedPlaylistStore(preferences, library);
      var playlists = store.load();
      if (playlists.isEmpty) playlists = await store.create('My Playlist');
      if (!mounted) return;
      setState(() {
        _store = store;
        _playlists = playlists;
        _selectedPlaylistId = playlists.first.id;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load playlists: $error';
        _loading = false;
      });
    }
  }

  Future<void> _refresh(Future<List<UnifiedPlaylist>> Function() action) async {
    final store = _store;
    if (store == null) return;
    try {
      final playlists = await action();
      if (!mounted) return;
      setState(() {
        _playlists = playlists;
        if (!playlists.any((p) => p.id == _selectedPlaylistId)) {
          _selectedPlaylistId = playlists.isEmpty ? null : playlists.first.id;
        }
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<String?> _askName(String title, [String initial = '']) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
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
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _create() async {
    final name = await _askName('Create playlist');
    if (name == null || name.trim().isEmpty || _store == null) return;
    await _refresh(() => _store!.create(name));
    final match = _playlists.where((p) => p.name == name.trim());
    if (match.isNotEmpty && mounted) {
      setState(() => _selectedPlaylistId = match.first.id);
    }
  }

  Future<void> _rename() async {
    final playlist = _selected;
    if (playlist == null) return;
    final name = await _askName('Rename playlist', playlist.name);
    if (name == null || name.trim().isEmpty) return;
    await _refresh(() => _store!.rename(playlist.id, name));
  }

  Future<void> _delete() async {
    final playlist = _selected;
    if (playlist == null || _store == null || _playlists.length <= 1) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text(
          'Delete ${playlist.name}? The original audio files will remain in your library.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _refresh(() => _store!.delete(playlist.id));
    }
  }

  Future<void> _addYoutube() async {
    final playlist = _selected;
    final raw = _youtubeController.text.trim();
    if (playlist == null || raw.isEmpty || _store == null) return;
    await _refresh(() => _store!.addYoutube(playlist.id, raw));
    if (_error == null) _youtubeController.clear();
  }

  Future<void> _addLocal() async {
    final playlist = _selected;
    final id = _selectedAudioId;
    if (playlist == null || id == null || _store == null) return;
    await _refresh(() => _store!.addLocal(playlist.id, id));
  }

  Future<void> _remove(UnifiedPlaylistEntry entry) async {
    final playlist = _selected;
    if (playlist == null || _store == null) return;
    await _refresh(() => _store!.remove(playlist.id, entry.id));
  }

  Future<void> _open(UnifiedPlaylistEntry entry) async {
    if (entry.source == PlaylistSource.youtubeLink && entry.url != null) {
      await launchUrl(
        Uri.parse(entry.url!),
        mode: LaunchMode.externalApplication,
      );
      return;
    }
    final studio = context.read<StudioController>();
    final index = studio.tracks.indexWhere(
      (track) => track.id == entry.sourceId,
    );
    if (index >= 0) {
      await studio.playTrack(index);
    } else {
      setState(
        () => _error = 'This local audio file is no longer in your library.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlist = _selected;
    final tracks = context
        .watch<StudioController>()
        .tracks
        .where((track) => track.id != null && track.isAvailable)
        .toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Unified Playlist',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Create playlist',
                  onPressed: _loading ? null : _create,
                  icon: const Icon(Icons.playlist_add),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'rename') _rename();
                    if (value == 'delete') _delete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            if (_loading)
              const LinearProgressIndicator()
            else if (_playlists.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: _selectedPlaylistId,
                decoration: const InputDecoration(labelText: 'Playlist'),
                items: [
                  for (final item in _playlists)
                    DropdownMenuItem(value: item.id, child: Text(item.name)),
                ],
                onChanged: (value) =>
                    setState(() => _selectedPlaylistId = value),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedAudioId,
              decoration: const InputDecoration(labelText: 'Add local audio'),
              items: [
                for (final track in tracks)
                  DropdownMenuItem(value: track.id, child: Text(track.name)),
              ],
              onChanged: (value) => setState(() => _selectedAudioId = value),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _selectedAudioId == null ? null : _addLocal,
                icon: const Icon(Icons.library_add),
                label: const Text('Add local track'),
              ),
            ),
            TextField(
              controller: _youtubeController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Add YouTube URL',
                hintText: 'https://youtu.be/…',
              ),
              onSubmitted: (_) => _addYoutube(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _addYoutube,
                icon: const Icon(Icons.link),
                label: const Text('Add YouTube link'),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            const Divider(),
            if (playlist == null || playlist.entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Add local tracks or YouTube links to start your queue.',
                ),
              )
            else
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: playlist.entries.length,
                onReorderItem: (oldIndex, newIndex) async {
                  await _refresh(
                    () => _store!.reorder(playlist.id, oldIndex, newIndex),
                  );
                },
                itemBuilder: (context, index) {
                  final entry = playlist.entries[index];
                  return ListTile(
                    key: ValueKey(entry.id),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      entry.source == PlaylistSource.localAudio
                          ? Icons.music_note
                          : Icons.smart_display,
                    ),
                    title: Text(entry.label),
                    subtitle: Text(
                      entry.source == PlaylistSource.localAudio
                          ? 'Local audio · EqualizerPro DSP'
                          : 'YouTube link · external playback',
                    ),
                    onTap: () => _open(entry),
                    trailing: IconButton(
                      tooltip: 'Remove',
                      onPressed: () => _remove(entry),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
