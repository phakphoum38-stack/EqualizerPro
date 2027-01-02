import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/dsp_parameter_mapper.dart';
import '../audio/live_eq.dart';
import '../audio/system_audio_eq_bridge.dart';
import '../library/local_audio_library.dart';
import 'studio_audio_handler.dart';
import 'studio_models.dart';
import 'track_eq_profile_store.dart';

class StudioController extends ChangeNotifier {
  StudioController({
    required this.audioEnabled,
    LocalAudioLibrary? localAudioLibrary,
    this.audioHandler,
  }) : _localLibrary = localAudioLibrary {
    final handler = audioHandler;
    if (handler != null) {
      handler.onPlay = () async {
        if (!isPlaying) await togglePlayback();
      };
      handler.onPause = () async {
        if (isPlaying) await togglePlayback();
      };
      handler.onStop = () async {
        if (isPlaying) await togglePlayback();
      };
      handler.onPrevious = () => skip(-1);
      handler.onNext = () => skip(1);
      handler.onSeek = (value) async {
        if (duration.inMilliseconds > 0) {
          await seek(value.inMilliseconds / duration.inMilliseconds);
        }
      };
      handler.onSkipToQueueItem = playTrack;
    }
  }

  static const _frequencies = <String>[
    '32',
    '64',
    '125',
    '250',
    '500',
    '1K',
    '2K',
    '4K',
    '8K',
    '16K',
  ];

  static const _supportedExtensions = <String>{'mp3', 'wav', 'ogg', 'flac'};

  final bool audioEnabled;
  final EqualizerAudioHandler? audioHandler;
  SoLoud? _engineInstance;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  StreamSubscription<StreamSoundEvent>? _soundEventSubscription;
  Timer? _meterTimer;
  AudioSource? _source;
  SoundHandle? _handle;
  AudioData? _audioData;
  SystemAudioEqBridge? _systemAudioEqBridge;
  bool _disposed = false;
  int? _lastPublishedAudioServiceSecond;
  String _audioOutputRouteLabel = 'System default route';
  Map<String, TrackEqProfile> _trackEqProfiles = {};
  Future<void> _trackProfileWriteQueue = Future<void>.value();
  List<double> _globalFallbackGains = _starterCurve;
  String _globalFallbackPresetName = 'Signature';

  String systemAudioEqStatus = 'idle';
  bool get isSystemAudioEqRunning =>
      WebLiveEq.running || (_systemAudioEqBridge?.isRunning ?? false);

  SoLoud get _engine => _engineInstance ??= SoLoud.instance;

  List<EqualizerBand> bands = List.generate(
    _frequencies.length,
    (index) => EqualizerBand(
      id: 'band-$index',
      frequency: _frequencies[index],
      gain: _starterCurve[index],
    ),
  );

  final List<AudioTrack> tracks = [];
  LocalAudioLibrary? _localLibrary;
  final List<EqualizerPreset> customPresets = [];

  int selectedTab = 0;
  String? pendingYoutubeVideoId;
  String? pendingYoutubeTitle;
  void openYoutubeVideo(String videoId, String title) {
    pendingYoutubeVideoId = videoId;
    pendingYoutubeTitle = title;
    selectedTab = 2;
    notifyListeners();
  }

  int? currentTrackIndex;
  bool isPlaying = false;
  bool isLoadingTrack = false;
  bool isDraggingFile = false;
  bool equalizerEnabled = true;
  bool isEngineReady = false;
  bool favorite = false;
  bool shuffle = false;
  bool repeat = false;
  double bassBoost = 0.42;
  double spatialAudio = 0.34;
  double stereoWidth = 0.68;
  double outputGain = 0.76;
  bool normalize = true;
  bool warmSaturation = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  List<double> waveSamples = const [];
  String activePresetName = 'Signature';
  String? message;
  bool messageIsError = false;

  static const List<double> _starterCurve = [
    3.2,
    4.5,
    2.1,
    -0.7,
    -1.8,
    0.4,
    2.8,
    4.2,
    3.1,
    1.5,
  ];

  static const List<EqualizerPreset> builtInPresets = [
    EqualizerPreset(
      name: 'Signature',
      description: 'Wide, detailed and punchy',
      icon: Icons.auto_awesome_rounded,
      gains: _starterCurve,
      accentValue: 0xFFC8FF3D,
    ),
    EqualizerPreset(
      name: 'Deep Bass',
      description: 'Weight without the mud',
      icon: Icons.speaker_group_rounded,
      gains: [6.0, 5.7, 4.1, 2.2, 0.2, -0.8, -0.5, 0.3, 1.0, 0.8],
      accentValue: 0xFFFF8B5D,
    ),
    EqualizerPreset(
      name: 'Vocal Focus',
      description: 'Clear speech and lyrics',
      icon: Icons.mic_rounded,
      gains: [-2.4, -1.9, -1.0, 0.8, 2.8, 4.8, 5.1, 3.0, 1.2, 0.0],
      accentValue: 0xFF5FE7FF,
    ),
    EqualizerPreset(
      name: 'Night Drive',
      description: 'Smooth, dark and immersive',
      icon: Icons.nightlight_round,
      gains: [4.1, 3.8, 2.5, 0.5, -1.6, -0.8, 1.1, 2.4, 1.2, -1.0],
      accentValue: 0xFFB28CFF,
    ),
    EqualizerPreset(
      name: 'Studio Flat',
      description: 'Honest reference response',
      icon: Icons.linear_scale_rounded,
      gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      accentValue: 0xFFE8EDF3,
    ),
    EqualizerPreset(
      name: 'Air & Detail',
      description: 'Open, bright high-end',
      icon: Icons.air_rounded,
      gains: [-1.0, -0.8, -0.4, 0.0, 0.7, 1.6, 2.5, 4.0, 5.4, 6.0],
      accentValue: 0xFFFFD86B,
    ),
  ];

  AudioTrack? get currentTrack => currentTrackIndex == null
      ? null
      : tracks.elementAtOrNull(currentTrackIndex!);

  List<EqualizerPreset> get allPresets => [...builtInPresets, ...customPresets];

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1);
  }

  bool get hasDecodedLocalAudio => _source != null && _validHandle != null;

  bool get isLocalOutputActive => isPlaying && hasDecodedLocalAudio;

  String get audioOutputRouteLabel => _audioOutputRouteLabel;

  bool get dspFiltersReady {
    if (!isEngineReady || !_engine.isInitialized) return false;
    try {
      final filters = _engine.filters;
      return filters.parametricEqFilter.isActive &&
          filters.bassBoostFilter.isActive &&
          filters.freeverbFilter.isActive &&
          filters.waveShaperFilter.isActive &&
          filters.compressorFilter.isActive &&
          filters.limiterFilter.isActive;
    } on Exception {
      return false;
    }
  }

  bool get isLocalDspLive => isLocalOutputActive && dspFiltersReady;

  String get audioDiagnosticsMessage {
    if (currentTrack == null) {
      return 'Import a local audio track to inspect its processing route.';
    }
    if (!isEngineReady) {
      return 'The SoLoud DSP engine is not ready on this device.';
    }
    if (!hasDecodedLocalAudio) {
      return isLoadingTrack
          ? 'The selected track is loading and being decoded.'
          : 'The decoded audio voice is not ready. '
                'Try playing the track again.';
    }
    if (!dspFiltersReady) {
      return 'One or more DSP filters are unavailable. Check the audio engine.';
    }
    if (_audioOutputRouteLabel == 'No output device') {
      return 'No audio output device is available. '
          'Connect a speaker or headphones.';
    }
    if (!isPlaying) {
      return 'The local audio route is ready. '
          'Press Play to start DSP processing.';
    }
    return 'Local audio is playing through the configured SoLoud DSP chain.';
  }

  Future<void> initialize() async {
    await _restoreSettings();
    await _restoreLocalTracks();
    if (!audioEnabled || _disposed) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
      if (_supportsAudioDeviceEnumeration) {
        try {
          _updateAudioOutputRoute(
            await session.getDevices(includeInputs: false),
          );
        } on Exception {
          // Device discovery is optional; it must not block local DSP startup.
        }
      }
      await _engine.init(
        automaticCleanup: true,
        bufferSize: 1024,
        channels: Channels.stereo,
        lowLatency: false,
      );
      _engine
        ..setGlobalVolume(outputGain)
        ..setVisualizationEnabled(true)
        ..setFftSmoothing(0.72);
      _audioData = AudioData(GetSamplesKind.wave);
      _configureDsp();
      _listenForAudioInterruptions(session);
      _startMeter();
      isEngineReady = true;
      notifyListeners();
    } catch (error) {
      isEngineReady = false;
      _setMessage(
        'DSP audio engine is unavailable on this device: $error',
        true,
      );
    }
  }

  bool get _supportsAudioDeviceEnumeration =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _listenForAudioInterruptions(AudioSession session) {
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) {
        final handle = _validHandle;
        if (handle != null && isPlaying) {
          _engine.setPause(handle, true);
          isPlaying = false;
          _publishAudioServiceState();
          notifyListeners();
        }
      }),
    );
    if (_supportsAudioDeviceEnumeration) {
      _subscriptions.add(
        session.devicesChangedEventStream.listen((_) async {
          try {
            final devices = await session.getDevices(includeInputs: false);
            if (_disposed) return;
            _updateAudioOutputRoute(devices);
            if (devices.isEmpty && isPlaying) {
              final handle = _validHandle;
              if (handle != null) _engine.setPause(handle, true);
              isPlaying = false;
              _publishAudioServiceState();
            }
            notifyListeners();
          } on Exception {
            // Keep the last known route when the platform cannot enumerate it.
          }
        }),
      );
    }
    _subscriptions.add(
      session.interruptionEventStream.listen((event) {
        if (!isEngineReady) return;
        if (event.begin) {
          if (event.type == AudioInterruptionType.duck) {
            _engine.fadeGlobalVolume(
              outputGain * 0.2,
              const Duration(milliseconds: 250),
            );
          } else {
            final handle = _validHandle;
            if (handle != null) _engine.setPause(handle, true);
            isPlaying = false;
            _publishAudioServiceState();
            notifyListeners();
          }
        } else if (event.type == AudioInterruptionType.duck) {
          _engine.fadeGlobalVolume(
            outputGain,
            const Duration(milliseconds: 250),
          );
        }
      }),
    );
  }

  void _updateAudioOutputRoute(Set<AudioDevice> devices) {
    final outputs = devices
        .where((device) => device.isOutput)
        .map((device) => device.name)
        .where((name) => name.trim().isNotEmpty)
        .toList(growable: false);
    _audioOutputRouteLabel = outputs.isEmpty
        ? 'No output device'
        : outputs.join(', ');
  }

  void _startMeter() {
    _meterTimer?.cancel();
    _meterTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_disposed || !isEngineReady) return;
      final handle = _validHandle;
      if (handle != null) {
        position = _engine.getPosition(handle);
        if (position.inSeconds != _lastPublishedAudioServiceSecond) {
          _lastPublishedAudioServiceSecond = position.inSeconds;
          _publishAudioServiceState();
        }
      }
      try {
        _audioData?.updateSamples();
        waveSamples =
            _audioData
                ?.getAudioData(alwaysReturnData: false)
                .map((sample) => sample.toDouble())
                .toList(growable: false) ??
            waveSamples;
      } on Exception {
        // Visualization is secondary to playback; keep the last valid frame.
      }
      notifyListeners();
    });
  }

  SoundHandle? get _validHandle {
    final handle = _handle;
    if (handle == null || !isEngineReady) return null;
    try {
      return _engine.getIsValidVoiceHandle(handle) ? handle : null;
    } on Exception {
      return null;
    }
  }

  void _configureDsp() {
    final equalizer = _engine.filters.parametricEqFilter;
    if (!equalizer.isActive) equalizer.activate();
    equalizer
      ..stftWindowSize.value = 2048
      ..numBands.value = bands.length.toDouble()
      ..wet.value = equalizerEnabled ? 1 : 0;
    _applyEqualizerBands();

    final bass = _engine.filters.bassBoostFilter;
    if (!bass.isActive) bass.activate();
    bass
      ..wet.value = bassBoost
      ..boost.value = DspParameterMapper.bassBoostMultiplier(bassBoost);

    final space = _engine.filters.freeverbFilter;
    if (!space.isActive) space.activate();
    space
      ..wet.value = DspParameterMapper.reverbWet(spatialAudio)
      ..roomSize.value = 0.2 + spatialAudio * 0.75
      ..damp.value = 0.28 + spatialAudio * 0.5
      ..width.value = stereoWidth;

    final warmth = _engine.filters.waveShaperFilter;
    if (!warmth.isActive) warmth.activate();
    warmth
      ..wet.value = warmSaturation ? 0.32 : 0
      ..amount.value = warmSaturation ? 0.18 : 0;

    final compressor = _engine.filters.compressorFilter;
    if (!compressor.isActive) compressor.activate();
    compressor
      ..wet.value = normalize ? 0.86 : 0
      ..threshold.value = -18
      ..makeupGain.value = 3
      ..kneeWidth.value = 6
      ..ratio.value = 3
      ..attackTime.value = 12
      ..releaseTime.value = 180;

    final limiter = _engine.filters.limiterFilter;
    if (!limiter.isActive) limiter.activate();
    limiter
      ..wet.value = 1
      ..threshold.value = -2
      ..outputCeiling.value = -0.6
      ..kneeWidth.value = 2
      ..attackTime.value = 1
      ..releaseTime.value = 100;
  }

  void _applyEqualizerBands() {
    WebLiveEq.setGains(_gainsInFrequencyOrder());
    if (!isEngineReady && !_engine.isInitialized) return;
    final equalizer = _engine.filters.parametricEqFilter;
    for (final band in bands) {
      final engineIndex = _bandIndex(band);
      equalizer.bandGain(engineIndex).value =
          DspParameterMapper.equalizerLinearGain(band.gain);
    }
  }

  int _bandIndex(EqualizerBand band) =>
      int.tryParse(band.id.split('-').last) ?? 0;

  List<double> _gainsInFrequencyOrder() => List.generate(
    bands.length,
    (index) => bands.firstWhere((band) => _bandIndex(band) == index).gain,
  );

  Future<void> _restoreSettings() async {
    final preferences = await SharedPreferences.getInstance();
    final savedGains = preferences.getStringList('eq.gains');
    if (savedGains?.length == bands.length) {
      bands = [
        for (var i = 0; i < bands.length; i++)
          bands[i].copyWith(
            gain: double.tryParse(savedGains![i]) ?? bands[i].gain,
          ),
      ];
    }
    final savedGlobalGains =
        preferences.getStringList('eq.global_gains') ?? savedGains;
    if (savedGlobalGains?.length == bands.length) {
      _globalFallbackGains = savedGlobalGains!
          .map((gain) => double.tryParse(gain) ?? 0)
          .map((gain) => gain.clamp(-12, 12).toDouble())
          .toList(growable: false);
    }
    _globalFallbackPresetName =
        preferences.getString('eq.global_preset') ??
        preferences.getString('eq.preset') ??
        _globalFallbackPresetName;
    _trackEqProfiles = TrackEqProfileStore(
      preferences,
    ).load(bandCount: bands.length);
    bands = [
      for (var i = 0; i < bands.length; i++)
        bands[i].copyWith(gain: _globalFallbackGains[i]),
    ];
    bassBoost = preferences.getDouble('effect.bass') ?? bassBoost;
    spatialAudio = preferences.getDouble('effect.spatial') ?? spatialAudio;
    stereoWidth = preferences.getDouble('effect.width') ?? stereoWidth;
    outputGain = preferences.getDouble('effect.output') ?? outputGain;
    normalize = preferences.getBool('effect.normalize') ?? normalize;
    warmSaturation = preferences.getBool('effect.warm') ?? warmSaturation;
    equalizerEnabled = preferences.getBool('eq.enabled') ?? equalizerEnabled;
    activePresetName = _globalFallbackPresetName;
    final encodedPresets = preferences.getString('eq.custom_presets');
    if (encodedPresets != null) {
      try {
        final decoded = jsonDecode(encodedPresets);
        if (decoded is List) {
          customPresets
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map<String, dynamic>>()
                  .where((item) {
                    final gains = item['gains'];
                    return item['name'] is String &&
                        gains is List &&
                        gains.length == bands.length &&
                        gains.every((gain) => gain is num);
                  })
                  .map(
                    (item) => EqualizerPreset(
                      name: (item['name'] as String).trim(),
                      description: 'Your saved DSP profile',
                      icon: Icons.tune_rounded,
                      gains: (item['gains'] as List)
                          .map(
                            (gain) => (gain as num)
                                .toDouble()
                                .clamp(-12, 12)
                                .toDouble(),
                          )
                          .toList(growable: false),
                      accentValue: 0xFFC8FF3D,
                      isCustom: true,
                    ),
                  )
                  .where((preset) => preset.name.isNotEmpty),
            );
        }
      } on FormatException {
        customPresets.clear();
      }
    }
    notifyListeners();
  }

  void _restoreEqForTrack(AudioTrack track) {
    final profile = track.id == null ? null : _trackEqProfiles[track.id!];
    final gains = profile?.gains ?? _globalFallbackGains;
    bands = [
      for (var i = 0; i < bands.length; i++) bands[i].copyWith(gain: gains[i]),
    ];
    activePresetName = profile?.presetName ?? _globalFallbackPresetName;
  }

  void _persistActiveEqProfile() {
    final trackId = currentTrack?.id;
    final gains = _gainsInFrequencyOrder();
    if (trackId == null) {
      _globalFallbackGains = List<double>.unmodifiable(gains);
      _globalFallbackPresetName = activePresetName;
      unawaited(_persistSettings());
      return;
    }
    _trackEqProfiles[trackId] = TrackEqProfile(
      presetName: activePresetName,
      gains: List<double>.unmodifiable(gains),
    );
    _queueTrackProfileSave();
  }

  void _queueTrackProfileSave() {
    final snapshot = Map<String, TrackEqProfile>.unmodifiable(_trackEqProfiles);
    _trackProfileWriteQueue = _trackProfileWriteQueue.then((_) async {
      final preferences = await SharedPreferences.getInstance();
      await TrackEqProfileStore(preferences).save(snapshot);
    });
    unawaited(_trackProfileWriteQueue);
  }

  Future<LocalAudioLibrary> _getLocalLibrary() async {
    return _localLibrary ??= LocalAudioLibrary(
      await SharedPreferences.getInstance(),
    );
  }

  Future<void> _restoreLocalTracks() async {
    try {
      final library = await _getLocalLibrary();
      final restored = <AudioTrack>[];
      for (final metadata in library.loadMetadata()) {
        final bytes = await library.read(metadata);
        restored.add(
          AudioTrack(
            id: metadata.id,
            name: metadata.name,
            extension: metadata.extension,
            size: metadata.size,
            bytes: bytes ?? Uint8List(0),
            isAvailable: bytes != null,
          ),
        );
      }
      if (_disposed) return;
      tracks
        ..clear()
        ..addAll(restored);
      _publishAudioServiceQueue();
      notifyListeners();
    } catch (error) {
      _setMessage('Saved audio library could not be restored: $error', true);
    }
  }

  Future<void> _persistSettings() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'eq.global_gains',
      _globalFallbackGains.map((gain) => gain.toStringAsFixed(2)).toList(),
    );
    await preferences.setString('eq.global_preset', _globalFallbackPresetName);
    await preferences.setStringList(
      'eq.gains',
      _gainsInFrequencyOrder().map((gain) => gain.toStringAsFixed(2)).toList(),
    );
    await preferences.setDouble('effect.bass', bassBoost);
    await preferences.setDouble('effect.spatial', spatialAudio);
    await preferences.setDouble('effect.width', stereoWidth);
    await preferences.setDouble('effect.output', outputGain);
    await preferences.setBool('effect.normalize', normalize);
    await preferences.setBool('effect.warm', warmSaturation);
    await preferences.setBool('eq.enabled', equalizerEnabled);
    await preferences.setString('eq.preset', activePresetName);
    await preferences.setString(
      'eq.custom_presets',
      jsonEncode(
        customPresets
            .map((preset) => {'name': preset.name, 'gains': preset.gains})
            .toList(growable: false),
      ),
    );
  }

  void selectTab(int index) {
    selectedTab = index;
    notifyListeners();
  }

  void setDraggingFile(bool value) {
    isDraggingFile = value;
    notifyListeners();
  }

  Future<void> pickAudioFiles({bool multiple = true}) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.any,
        allowMultiple: multiple,
        withData: true,
      );
      if (result == null) return;
      for (final file in result.files) {
        final bytes = file.bytes ?? await file.xFile.readAsBytes();
        await addAudioBytes(file.name, bytes);
      }
    } catch (error) {
      _setMessage('Could not open the selected file: $error', true);
    }
  }

  Future<void> addDroppedFiles(List<DropItem> files) async {
    isDraggingFile = false;
    for (final file in files) {
      try {
        final bytes = await file.readAsBytes();
        await addAudioBytes(file.name, bytes);
      } catch (error) {
        _setMessage('Could not read ${file.name}: $error', true);
      }
    }
  }

  Future<void> addAudioBytes(String fileName, Uint8List bytes) async {
    final extension = fileName.split('.').last.toLowerCase();
    if (!_supportedExtensions.contains(extension)) {
      final decoded = utf8.decode(
        bytes.take(200000).toList(),
        allowMalformed: true,
      );
      final match = RegExp(
        r'(?:youtu\.be/|youtube\.com/(?:watch\?v=|shorts/|live/|embed/))'
        r'([A-Za-z0-9_-]{11})',
      ).firstMatch('$fileName $decoded');
      if (match != null) {
        pendingYoutubeVideoId = match.group(1);
        selectedTab = 2;
        _setMessage('Opening YouTube link in the Video tab.');
        notifyListeners();
        return;
      }
      _setMessage('Unsupported file. Try MP3, WAV, OGG or FLAC.', true);
      return;
    }
    if (bytes.isEmpty) {
      _setMessage('$fileName is empty.', true);
      return;
    }
    try {
      final library = await _getLocalLibrary();
      final stored = await library.importBytes(fileName, bytes);
      final existingIndex = tracks.indexWhere((track) => track.id == stored.id);
      if (existingIndex >= 0 && tracks[existingIndex].isAvailable) {
        _setMessage('${stored.name} is already in your library.');
        return;
      }
      final restoredTrack = AudioTrack(
        id: stored.id,
        name: stored.name,
        extension: stored.extension,
        size: stored.size,
        bytes: bytes,
        isAvailable: true,
      );
      if (existingIndex >= 0) {
        tracks[existingIndex] = restoredTrack;
        await playTrack(existingIndex, autoPlay: false);
        _setMessage('${stored.name} was restored to your device library.');
        return;
      }
      tracks.add(restoredTrack);
      _publishAudioServiceQueue();
      await playTrack(tracks.length - 1, autoPlay: false);
      _setMessage(
        '${stored.name} saved to your device library with live DSP enabled.',
      );
    } catch (error) {
      _setMessage(
        'Could not save $fileName to the local library: $error',
        true,
      );
    }
  }

  Future<void> removeTrack(int index) async {
    if (index < 0 || index >= tracks.length) return;
    final track = tracks[index];
    if (track.id != null) {
      await (await _getLocalLibrary()).remove(track.id!);
      if (_trackEqProfiles.remove(track.id) != null) {
        _queueTrackProfileSave();
      }
    }
    if (currentTrackIndex == index) {
      await _releaseCurrentSource();
      currentTrackIndex = null;
      isPlaying = false;
      position = Duration.zero;
      duration = Duration.zero;
    } else if (currentTrackIndex != null && currentTrackIndex! > index) {
      currentTrackIndex = currentTrackIndex! - 1;
    }
    tracks.removeAt(index);
    _publishAudioServiceQueue();
    if (currentTrack == null) audioHandler?.clearCurrentItem();
    _publishAudioServiceState();
    notifyListeners();
  }

  Future<void> reorderTracks(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= tracks.length ||
        newIndex < 0 ||
        newIndex >= tracks.length) {
      return;
    }
    final track = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, track);
    if (track.id != null) {
      await (await _getLocalLibrary()).reorder(oldIndex, newIndex);
    }
    final selectedIndex = currentTrackIndex;
    if (selectedIndex != null) {
      if (selectedIndex == oldIndex) {
        currentTrackIndex = newIndex;
      } else if (oldIndex < selectedIndex && newIndex >= selectedIndex) {
        currentTrackIndex = selectedIndex - 1;
      } else if (oldIndex > selectedIndex && newIndex <= selectedIndex) {
        currentTrackIndex = selectedIndex + 1;
      }
    }
    _publishAudioServiceQueue();
    notifyListeners();
  }

  Future<void> playTrack(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= tracks.length) return;
    if (!tracks[index].isAvailable || tracks[index].bytes.isEmpty) {
      _setMessage(
        'This saved audio file is unavailable. Remove it and import it again.',
        true,
      );
      return;
    }
    currentTrackIndex = index;
    _restoreEqForTrack(tracks[index]);
    position = Duration.zero;
    duration = Duration.zero;
    waveSamples = const [];
    isLoadingTrack = true;
    notifyListeners();
    if (!isEngineReady) {
      isLoadingTrack = false;
      _setMessage('The DSP audio engine is not ready on this device.', true);
      return;
    }
    try {
      _applyEqualizerBands();
      await _releaseCurrentSource();
      final track = tracks[index];
      _source = await _engine.loadMem(
        'session-$index-${track.name}.${track.extension.toLowerCase()}',
        track.bytes,
        mode: LoadMode.memory,
      );
      duration = _engine.getLength(_source!);
      _handle = _engine.play(_source!, paused: !autoPlay, looping: repeat);
      _soundEventSubscription = _source!.soundEvents.listen((event) {
        if (event.event == SoundEventType.handleIsNoMoreValid &&
            event.handle == _handle) {
          isPlaying = false;
          position = duration;
          _handle = null;
          _publishAudioServiceState();
          notifyListeners();
          unawaited(_handleTrackCompleted());
        }
      });
      isPlaying = autoPlay;
      _publishAudioServiceQueue();
      _publishAudioServiceState();
    } catch (error) {
      isPlaying = false;
      _publishAudioServiceState();
      _setMessage('This audio file could not be decoded: $error', true);
    } finally {
      isLoadingTrack = false;
      notifyListeners();
    }
  }

  /// Starts best-effort Android playback capture and routes permitted PCM
  /// through this controller's already-configured SoLoud DSP engine.
  Future<void> startSystemAudioEq() async {
    if (!kIsWeb && (!audioEnabled || !isEngineReady)) {
      _setMessage('The DSP audio engine is not ready on this device.', true);
      return;
    }
    if (kIsWeb) {
      try {
        await WebLiveEq.start(_gainsInFrequencyOrder());
        systemAudioEqStatus = 'live';
      } catch (error) {
        systemAudioEqStatus = 'error';
        _setMessage(
          error.toString().contains('getDisplayMedia')
              ? 'Tab audio capture needs Chrome or Edge on a computer. '
                    'Mobile browsers cannot capture tab audio.'
              : 'Tab audio EQ could not start: $error',
          true,
        );
      }
      notifyListeners();
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      _setMessage(
        'System audio EQ capture is available on Android only.',
        true,
      );
      return;
    }
    final bridge = _systemAudioEqBridge ??= SystemAudioEqBridge(
      engine: _engine,
      onStatus: (status) {
        if (_disposed) return;
        systemAudioEqStatus = status;
        notifyListeners();
      },
    );
    try {
      await bridge.start();
    } catch (error) {
      systemAudioEqStatus = 'error';
      _setMessage('System audio EQ could not start: $error', true);
    }
  }

  Future<void> stopSystemAudioEq() async {
    WebLiveEq.stop();
    final bridge = _systemAudioEqBridge;
    if (bridge == null) return;
    await bridge.stop();
    systemAudioEqStatus = 'stopped';
    notifyListeners();
  }

  void _publishAudioServiceQueue() {
    final handler = audioHandler;
    if (handler == null) return;
    handler.publishQueue(
      tracks
          .asMap()
          .entries
          .map((entry) {
            final track = entry.value;
            return MediaItem(
              id: track.id ?? 'local-session:${track.name}',
              title: track.name,
              artist: 'Local audio',
              duration: entry.key == currentTrackIndex ? duration : null,
              extras: {'source': 'local', 'extension': track.extension},
            );
          })
          .toList(growable: false),
      currentIndex: currentTrackIndex,
    );
  }

  void _publishAudioServiceState() {
    audioHandler?.publishPlaybackState(
      playing: isPlaying,
      position: position,
      duration: duration,
      queueIndex: currentTrackIndex,
      repeat: repeat,
      shuffle: shuffle,
    );
  }

  Future<void> _releaseCurrentSource() async {
    await _soundEventSubscription?.cancel();
    _soundEventSubscription = null;
    final handle = _validHandle;
    if (handle != null) await _engine.stop(handle);
    _handle = null;
    final source = _source;
    _source = null;
    if (source != null && _engine.isInitialized) {
      await _engine.disposeSource(source);
    }
  }

  Future<void> togglePlayback() async {
    if (currentTrack == null) {
      _setMessage('Drop an audio file here first.');
      return;
    }
    if (!isEngineReady) {
      _setMessage('The DSP audio engine is not ready on this device.', true);
      return;
    }
    try {
      var handle = _validHandle;
      if (handle == null) {
        await playTrack(currentTrackIndex!);
        return;
      }
      final shouldPause = !_engine.getPause(handle);
      _engine.setPause(handle, shouldPause);
      isPlaying = !shouldPause;
      _publishAudioServiceState();
      notifyListeners();
    } catch (error) {
      _setMessage('Playback failed: $error', true);
    }
  }

  Future<void> seek(double value) async {
    final handle = _validHandle;
    if (handle == null || duration == Duration.zero) return;
    _engine.seek(
      handle,
      Duration(milliseconds: (duration.inMilliseconds * value).round()),
    );
    position = _engine.getPosition(handle);
    _publishAudioServiceState();
    notifyListeners();
  }

  Future<void> skip(int direction) async {
    if (tracks.isEmpty) return;
    var next = (currentTrackIndex ?? 0) + direction;
    if (repeat || shuffle) {
      next = shuffle
          ? math.Random().nextInt(tracks.length)
          : (next + tracks.length) % tracks.length;
    } else {
      next = next.clamp(0, tracks.length - 1);
    }
    await playTrack(next);
  }

  Future<void> _handleTrackCompleted() async {
    if (_disposed || currentTrackIndex == null) return;
    if (repeat) {
      await playTrack(currentTrackIndex!);
    } else if (currentTrackIndex! < tracks.length - 1) {
      await skip(1);
    }
  }

  void updateBand(int index, double value) {
    bands[index] = bands[index].copyWith(gain: value);
    activePresetName = 'Custom mix';
    _runDsp(_applyEqualizerBands);
    notifyListeners();
    _persistActiveEqProfile();
  }

  void reorderBand(int oldIndex, int newIndex) {
    final band = bands.removeAt(oldIndex);
    bands.insert(newIndex, band);
    activePresetName = 'Custom order';
    notifyListeners();
  }

  void applyPreset(EqualizerPreset preset) {
    bands = [
      for (final band in bands)
        band.copyWith(gain: preset.gains[_bandIndex(band)]),
    ];
    activePresetName = preset.name;
    _runDsp(_applyEqualizerBands);
    notifyListeners();
    _persistActiveEqProfile();
    _setMessage('${preset.name} preset is processing live audio.');
  }

  void resetEqualizer() {
    applyPreset(builtInPresets.first);
  }

  Future<void> saveCustomPreset(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      _setMessage('Enter a name for this preset.', true);
      return;
    }
    final normalizedName = cleanName.toLowerCase();
    if (builtInPresets.any(
      (preset) => preset.name.toLowerCase() == normalizedName,
    )) {
      _setMessage('That name is already used by a built-in preset.', true);
      return;
    }
    customPresets.removeWhere(
      (preset) => preset.name.toLowerCase() == normalizedName,
    );
    if (customPresets.length >= 50) customPresets.removeAt(0);
    customPresets.add(
      EqualizerPreset(
        name: cleanName,
        description: 'Your saved DSP profile',
        icon: Icons.tune_rounded,
        gains: _gainsInFrequencyOrder(),
        accentValue: 0xFFC8FF3D,
        isCustom: true,
      ),
    );
    activePresetName = cleanName;
    _persistActiveEqProfile();
    await _persistSettings();
    await _trackProfileWriteQueue;
    notifyListeners();
    _setMessage('$cleanName saved on this device.');
  }

  void toggleEqualizer() {
    equalizerEnabled = !equalizerEnabled;
    _runDsp(() {
      _engine.filters.parametricEqFilter.wet.value = equalizerEnabled ? 1 : 0;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void toggleFavorite() {
    favorite = !favorite;
    notifyListeners();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    _publishAudioServiceState();
    notifyListeners();
  }

  void toggleRepeat() {
    repeat = !repeat;
    final handle = _validHandle;
    if (handle != null) _engine.setLooping(handle, repeat);
    _publishAudioServiceState();
    notifyListeners();
  }

  void setBassBoost(double value) {
    bassBoost = value;
    _runDsp(() {
      final filter = _engine.filters.bassBoostFilter;
      filter
        ..wet.value = value
        ..boost.value = 1 + value * 6;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void setSpatialAudio(double value) {
    spatialAudio = value;
    _runDsp(() {
      final filter = _engine.filters.freeverbFilter;
      filter
        ..wet.value = value * 0.42
        ..roomSize.value = 0.2 + value * 0.75
        ..damp.value = 0.28 + value * 0.5;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void setStereoWidth(double value) {
    stereoWidth = value;
    _runDsp(() {
      _engine.filters.freeverbFilter.width.value = value;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void setOutputGain(double value) {
    outputGain = value;
    _runDsp(
      () => _engine.setGlobalVolume(DspParameterMapper.outputGain(value)),
    );
    notifyListeners();
    unawaited(_persistSettings());
  }

  void toggleNormalize() {
    normalize = !normalize;
    _runDsp(() {
      _engine.filters.compressorFilter.wet.value = normalize ? 0.86 : 0;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void toggleWarmSaturation() {
    warmSaturation = !warmSaturation;
    _runDsp(() {
      final filter = _engine.filters.waveShaperFilter;
      filter
        ..wet.value = warmSaturation ? 0.32 : 0
        ..amount.value = warmSaturation ? 0.18 : 0;
    });
    notifyListeners();
    unawaited(_persistSettings());
  }

  void _runDsp(VoidCallback operation) {
    if (!isEngineReady || !_engine.isInitialized) return;
    try {
      operation();
    } catch (error) {
      _setMessage('DSP update failed: $error', true);
    }
  }

  void clearMessage() {
    message = null;
    notifyListeners();
  }

  void _setMessage(String value, [bool isError = false]) {
    message = value;
    messageIsError = isError;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _meterTimer?.cancel();
    unawaited(_soundEventSubscription?.cancel());
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _audioData?.dispose();
    final engine = _engineInstance;
    final bridge = _systemAudioEqBridge;
    if (bridge != null) {
      unawaited(
        bridge.stop().whenComplete(() {
          if (engine?.isInitialized ?? false) engine!.deinit();
        }),
      );
    } else if (engine?.isInitialized ?? false) {
      engine!.deinit();
    }
    super.dispose();
  }
}
