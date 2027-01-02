import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'system_audio_capture.dart';

/// Routes explicitly permitted Android playback-capture PCM through SoLoud.
///
/// The existing StudioController owns and configures SoLoud's global DSP
/// filters. This bridge feeds the captured PCM into that same engine; it does
/// not persist or record captured audio.
class SystemAudioEqBridge {
  SystemAudioEqBridge({
    SoLoud? engine,
    SystemAudioCapture? capture,
    ValueChanged<String>? onStatus,
  }) : _engine = engine ?? SoLoud.instance,
       _capture = capture ?? SystemAudioCapture(),
       _onStatus = onStatus;

  static const int _sampleRate = 48000;
  static const int _maxBufferedBytes = 256 * 1024;

  final SoLoud _engine;
  final SystemAudioCapture _capture;
  final ValueChanged<String>? _onStatus;

  StreamSubscription<Object?>? _subscription;
  AudioSource? _source;
  SoundHandle? _handle;
  bool _starting = false;
  bool _stopped = true;

  bool get isRunning => !_stopped && _source != null;

  Future<void> start() async {
    if (_starting || isRunning) return;
    _starting = true;
    _stopped = false;
    try {
      if (!_engine.isInitialized) {
        await _engine.init(sampleRate: _sampleRate, channels: Channels.stereo);
      }

      // The StudioController configures the engine-wide EQ/effects. Reuse
      // that engine so captured samples traverse the same DSP chain.
      _source = _engine.setBufferStream(
        bufferingType: BufferingType.released,
        maxBufferSizeBytes: _maxBufferedBytes,
        sampleRate: _sampleRate,
        channels: Channels.stereo,
        format: BufferType.s16le,
      );
      _handle = _engine.play(_source!);
      _subscription = _capture.events.listen(
        _onCaptureEvent,
        onError: (Object error, StackTrace stack) {
          _onStatus?.call('error: $error');
          unawaited(stop());
        },
      );

      final result = await _capture.requestCapture();
      final status = result['status'] as String? ?? 'unknown';
      _onStatus?.call(status);
      if (status != 'consent_granted_starting') {
        await stop();
      }
    } catch (error) {
      _onStatus?.call('error: $error');
      await stop();
      rethrow;
    } finally {
      _starting = false;
    }
  }

  void _onCaptureEvent(Object? event) {
    if (_stopped || event is! Map) return;
    if (event['type'] == 'state') {
      final status = event['status'] as String? ?? 'unknown';
      _onStatus?.call(status);
      if (status == 'error' ||
          status == 'revoked' ||
          status == 'permission_denied' ||
          status == 'denied' ||
          status == 'unavailable') {
        unawaited(stop());
      }
      return;
    }

    if (event['type'] != 'pcm') return;
    final data = event['data'];
    if (data is! Uint8List || data.isEmpty || _source == null) return;
    try {
      // SoLoud's released stream discards consumed chunks and has a hard
      // maximum buffer. It avoids an unbounded Dart-side PCM queue.
      _engine.addAudioDataStream(_source!, data);
    } catch (error) {
      _onStatus?.call('dsp_error: $error');
      unawaited(stop());
    }
  }

  Future<void> stop() async {
    if (_stopped && _source == null) return;
    _stopped = true;
    await _capture.stopCapture();
    await _subscription?.cancel();
    _subscription = null;

    final handle = _handle;
    _handle = null;
    if (handle != null && _engine.isInitialized) {
      try {
        await _engine.stop(handle);
      } on Exception {
        // Capture may already have ended or the engine may be shutting down.
      }
    }

    final source = _source;
    _source = null;
    if (source != null && _engine.isInitialized) {
      await _engine.disposeSource(source);
    }
    _onStatus?.call('stopped');
  }
}
