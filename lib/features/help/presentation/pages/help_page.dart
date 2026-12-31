import 'package:flutter/material.dart';

import '../../../../core/markdown/markdown_runtime.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _help = '''
# Getting started

1. Open **Studio** and import MP3, WAV, OGG, or FLAC audio.
2. Use the play controls to listen to local audio.
3. Adjust the 10-band EQ and effects while audio is playing.
4. Open **Presets** to apply a built-in profile or save your own custom preset.
5. Your EQ settings and custom presets are saved on this device. Imported audio files remain in the current session and are not uploaded.

## Custom presets

Give a preset a name when saving it. A preset with the same name is replaced by the newest settings. Presets are stored locally with this app installation.

## YouTube

YouTube playback uses the official YouTube player. The local SoLoud EQ and DSP chain does **not** process YouTube audio; it only processes imported local audio files.

## EQ guide

The EQ guide is an offline set of basic suggestions, not a connected AI model. Start with small changes (about 1–2 dB) and compare at a comfortable listening volume.

## GitHub tools

The GitHub workspace currently reads Pull Requests only. It does not push files automatically. Never paste a token into a shared or untrusted device.
''';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080B11),
      appBar: AppBar(title: const Text('Help & guide')),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: EqMarkdownViewer(data: _help),
      ),
    );
  }
}
