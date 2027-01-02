import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../playlist/unified_playlist_panel.dart';
import '../../studio/studio_controller.dart';
import '../../studio/studio_pages.dart';
import '../../studio/studio_models.dart';
import '../../studio/studio_painters.dart';
import '../../youtube/youtube_playback_controller.dart';

// Responsive landing hub for the four primary destinations and quick actions.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<StudioController>();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              const SizedBox(height: 14),
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF7C3AED),
                      Color(0xFFEC4899),
                      Color(0xFF2563EB),
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x557C3AED),
                      blurRadius: 34,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(22),
                child: const CustomPaint(
                  painter: SpectrumLogoPainter(color: Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'EqualizerPro',
                style: Theme.of(context).textTheme.displaySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 7),
              const Text(
                'Play • Watch • Equalize',
                style: TextStyle(color: Color(0xFFA1A1C0), fontSize: 13),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 64,
                width: double.infinity,
                child: CustomPaint(painter: _HomeWavePainter()),
              ),
              const SizedBox(height: 20),
              _HomeMenuCard(
                icon: Icons.music_note_rounded,
                title: 'Music Player',
                subtitle: 'เล่นเพลงและ Playlist',
                color: const Color(0xFF8B5CF6),
                onTap: () => controller.selectTab(1),
              ),
              const SizedBox(height: 12),
              _HomeMenuCard(
                icon: Icons.play_circle_outline_rounded,
                title: 'YouTube Video',
                subtitle: 'ดูวิดีโอในแอป',
                color: const Color(0xFFFF4545),
                onTap: () => controller.selectTab(2),
              ),
              const SizedBox(height: 12),
              _HomeMenuCard(
                icon: Icons.tune_rounded,
                title: 'Equalizer',
                subtitle: 'ปรับเสียงขั้นสูง',
                color: const Color(0xFF3B82F6),
                onTap: () => controller.selectTab(3),
              ),
              const SizedBox(height: 12),
              _HomeMenuCard(
                icon: Icons.queue_music_rounded,
                title: 'Playlist',
                subtitle: 'รายการโปรดของคุณ',
                color: const Color(0xFF22C55E),
                onTap: () => controller.selectTab(1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeMenuCard extends StatelessWidget {
  const _HomeMenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xE615152B),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 27),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFA1A1C0),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF8E8EA8)),
            ],
          ),
        ),
      ),
    );
  }
}

class MusicLibraryScreen extends StatelessWidget {
  const MusicLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: const Column(
            children: [
              PlayerPanel(),
              SizedBox(height: 14),
              UnifiedPlaylistPanel(),
            ],
          ),
        ),
      ),
    );
  }
}

class EqualizerScreen extends StatelessWidget {
  const EqualizerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: const Column(
            children: [
              EffectsPanel(),
              SizedBox(height: 14),
              SizedBox(height: 360, child: PresetsPage()),
              SizedBox(height: 14),
              EqualizerPanel(),
              SizedBox(height: 14),
              AudioDiagnosticsPanel(),
            ],
          ),
        ),
      ),
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<StudioController>();
    final youtube = context.watch<YoutubePlaybackController?>();
    final AudioTrack? track = controller.currentTrack;
    if (track == null || (youtube?.hasVideo ?? false)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: const Color(0xFF1C1C38),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () => controller.selectTab(1),
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFF2563EB)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const Text(
                        'Music Player • Local audio',
                        style: TextStyle(
                          color: Color(0xFFA1A1C0),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: controller.isPlaying ? 'Pause' : 'Play',
                  onPressed: controller.togglePlayback,
                  icon: Icon(
                    controller.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: const Color(0xFFB794F6),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0x007C3AED),
          Color(0xFF7C3AED),
          Color(0xFFEC4899),
          Color(0xFF2563EB),
          Color(0x002563EB),
        ],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var x = 0.0; x <= size.width; x += 2) {
      final y =
          size.height / 2 +
          12 *
              (0.55 * math.sin(x / size.width * 18) +
                  0.3 * math.sin(x / size.width * 31));
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
