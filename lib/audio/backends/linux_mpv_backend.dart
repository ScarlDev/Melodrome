import 'dart:async';

import 'package:media_kit/media_kit.dart' hide Track;

import '../../core/logging/app_logger.dart';
import '../models/playback_models.dart';
import '../mpris/linux_mpris_service.dart';
import 'audio_backend.dart';

/// Backend nativo de escritorio Linux basado en `libmpv` (`media_kit`) + D-Bus MPRIS2.
/// Configurado sin salida de vídeo (`vo: 'null'`) y caché de stream ajustada a 8 MB
/// para minimizar consumo de RAM/VRAM manteniendo reproducción *gapless* en FLAC/Opus/MP3.
class LinuxMpvAudioBackend implements AudioBackend {
  LinuxMpvAudioBackend({
    this.onMprisLoopChanged,
    this.onMprisShuffleChanged,
    this.onMprisVolumeChanged,
  });

  final Future<void> Function(RepeatMode mode)? onMprisLoopChanged;
  final Future<void> Function(bool enabled)? onMprisShuffleChanged;
  final Future<void> Function(double volume)? onMprisVolumeChanged;

  final _eventsController = StreamController<BackendPlaybackEvent>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _bufferedController = StreamController<Duration>.broadcast();
  final _commandsController = StreamController<SystemMediaCommand>.broadcast();

  final List<StreamSubscription<Object?>> _subscriptions = [];

  Player? _player;
  LinuxMprisService? _mpris;
  bool _initialized = false;
  int _playlistLength = 0;
  Duration _lastEmittedPosition = Duration.zero;

  @override
  Future<void> init() async {
    if (_initialized) return;
    MediaKit.ensureInitialized();

    final player = Player(
      configuration: const PlayerConfiguration(
        vo: 'null',
        osc: false,
        libass: false,
        title: 'Melodrome',
        bufferSize: 8 * 1024 * 1024,
      ),
    );
    _player = player;
    await _applyAudioOnlyTuning(player);

    _subscriptions.addAll([
      player.stream.playing.listen((playing) {
        _eventsController.add(BackendPlaybackEvent(isPlaying: playing));
      }),
      player.stream.buffering.listen((buffering) {
        _eventsController.add(BackendPlaybackEvent(isBuffering: buffering));
      }),
      player.stream.playlist.listen((playlist) {
        _playlistLength = playlist.medias.length;
        if (playlist.medias.isNotEmpty) {
          _eventsController.add(
            BackendPlaybackEvent(currentIndex: playlist.index),
          );
        }
      }),
      player.stream.duration.listen((duration) {
        _eventsController.add(BackendPlaybackEvent(duration: duration));
      }),
      player.stream.completed.listen((completed) {
        if (completed) {
          _eventsController.add(
            const BackendPlaybackEvent(trackCompleted: true),
          );
        }
      }),
      player.stream.position.listen((position) {
        // Muestreo a ~250ms para reducir consumo de CPU en la UI.
        if ((position.inMilliseconds - _lastEmittedPosition.inMilliseconds)
                    .abs() >=
                220 ||
            position == Duration.zero) {
          _lastEmittedPosition = position;
          _positionController.add(position);
          _mpris?.updatePosition(position);
        }
      }),
      player.stream.buffer.listen(_bufferedController.add),
      player.stream.error.listen(_handleMpvError),
    ]);

    final mpris = LinuxMprisService(
      callbacks: MprisCommandCallbacks(
        onPlay: () async => _commandsController.add(SystemMediaCommand.play),
        onPause: () async => _commandsController.add(SystemMediaCommand.pause),
        onPlayPause: () async =>
            _commandsController.add(SystemMediaCommand.playPause),
        onStop: () async => _commandsController.add(SystemMediaCommand.stop),
        onNext: () async => _commandsController.add(SystemMediaCommand.next),
        onPrevious: () async =>
            _commandsController.add(SystemMediaCommand.previous),
        onSeekRelative: (offset) async {
          final current = _player?.state.position ?? Duration.zero;
          final target = current + offset;
          await seek(target.isNegative ? Duration.zero : target);
        },
        onSetPosition: (pos) => seek(pos),
        onSetLoopStatus: (mode) async {
          await setRepeatMode(mode);
          await onMprisLoopChanged?.call(mode);
        },
        onSetShuffle: (enabled) async {
          await onMprisShuffleChanged?.call(enabled);
        },
        onSetVolume: (vol) async {
          await setVolume(vol);
          await onMprisVolumeChanged?.call(vol);
        },
      ),
    );
    await mpris.start();
    _mpris = mpris;
    _initialized = true;
  }

  /// Ajustes de libmpv para modo exclusivo de audio y bajo consumo:
  /// - Sin decodificar carátulas embebidas (`audio-display=no`, `vid=no`).
  /// - Precarga de la siguiente pista para *gapless* real por red.
  /// - Caché de demuxer acotada para no inflar la RAM con FLAC grandes.
  Future<void> _applyAudioOnlyTuning(Player player) async {
    final platform = player.platform;
    if (platform is! NativePlayer) return;
    const props = <String, String>{
      'audio-display': 'no',
      'vid': 'no',
      'prefetch-playlist': 'yes',
      'gapless-audio': 'weak',
      'cache': 'yes',
      'demuxer-max-bytes': '16MiB',
      'demuxer-max-back-bytes': '4MiB',
      'network-timeout': '20',
    };
    for (final entry in props.entries) {
      try {
        await platform.setProperty(entry.key, entry.value);
      } catch (error) {
        AppLogger.warn('mpv: no se pudo aplicar ${entry.key}: $error');
      }
    }
  }

  /// libmpv emite como "error" muchos avisos no fatales (pistas de vídeo
  /// embebidas, metadatos raros...). Solo se notifica fallo si, pasado un
  /// margen, el reproductor realmente no está sonando.
  Timer? _errorCheckTimer;

  void _handleMpvError(String errorText) {
    if (errorText.trim().isEmpty) return;
    AppLogger.warn('mpv: $errorText');
    _errorCheckTimer?.cancel();
    _errorCheckTimer = Timer(const Duration(milliseconds: 2500), () {
      final player = _player;
      if (player == null || _playlistLength == 0) return;
      final state = player.state;
      final stalled = !state.playing ||
          (state.duration == Duration.zero && !state.buffering);
      if (stalled && !state.completed) {
        AppLogger.error('mpv: reproducción detenida tras error: $errorText');
        _eventsController.add(
          const BackendPlaybackEvent(
            isPlaying: false,
            isBuffering: false,
            errorMessage: 'No se pudo reproducir la pista (red o formato).',
          ),
        );
      }
    });
  }

  @override
  Future<void> setPlaylist({
    required List<ResolvedQueueItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    await init();
    final player = _player!;
    if (items.isEmpty) {
      _playlistLength = 0;
      await player.stop();
      return;
    }

    final safeIndex = initialIndex.clamp(0, items.length - 1);
    final medias = items
        .map((item) => Media(item.playableUri.toString()))
        .toList(growable: false);

    _playlistLength = medias.length;
    await player.open(
      Playlist(medias, index: safeIndex),
      play: autoPlay,
    );

    if (initialPosition > Duration.zero) {
      await player.seek(initialPosition);
    }
  }

  @override
  Future<void> insertQueueItem(int index, ResolvedQueueItem item) async {
    final player = _player;
    if (player == null) return;
    final currentLen = _playlistLength;
    await player.add(Media(item.playableUri.toString()));
    _playlistLength = currentLen + 1;
    final clamped = index.clamp(0, currentLen);
    if (clamped < currentLen) {
      await player.move(currentLen, clamped);
    }
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    final player = _player;
    if (player == null || index < 0 || index >= _playlistLength) return;
    await player.remove(index);
    if (_playlistLength > 0) {
      _playlistLength -= 1;
    }
  }

  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    final player = _player;
    if (player == null) return;
    if (oldIndex < 0 ||
        oldIndex >= _playlistLength ||
        newIndex < 0 ||
        newIndex >= _playlistLength) {
      return;
    }
    await player.move(oldIndex, newIndex);
  }

  @override
  Future<void> play() async {
    await _player?.play();
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  Future<void> seek(Duration position, {int? index}) async {
    final player = _player;
    if (player == null) return;
    if (index != null && index >= 0 && index < _playlistLength) {
      // `jump` ya arranca la pista en 0:00; hacer seek inmediatamente sobre un
      // archivo aún no cargado provoca condiciones de carrera en libmpv.
      await player.jump(index);
      if (position > Duration.zero) {
        await player.seek(position);
      }
    } else {
      await player.seek(position);
    }
    _lastEmittedPosition = position;
    _positionController.add(position);
    _mpris?.updatePosition(position, emitSeeked: true);
  }

  @override
  Future<void> skipToNext() async {
    await _player?.next();
  }

  @override
  Future<void> skipToPrevious() async {
    await _player?.previous();
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    final playlistMode = switch (mode) {
      RepeatMode.off => PlaylistMode.none,
      RepeatMode.all => PlaylistMode.loop,
      RepeatMode.one => PlaylistMode.single,
    };
    await _player?.setPlaylistMode(playlistMode);
  }

  @override
  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    await _player?.setVolume(clamped * 100.0);
  }

  @override
  void syncSystemMetadata({
    required ResolvedQueueItem? currentItem,
    required bool isPlaying,
    required bool hasQueue,
    required bool canGoNext,
    required bool canGoPrevious,
    required RepeatMode repeatMode,
    required bool shuffleEnabled,
    required double volume,
    required Duration duration,
  }) {
    _mpris?.updatePlaybackSnapshot(
      track: currentItem?.track,
      coverArtUrl: currentItem?.coverArtUrl,
      isPlaying: isPlaying,
      hasQueue: hasQueue,
      canGoNext: canGoNext,
      canGoPrevious: canGoPrevious,
      repeatMode: repeatMode,
      shuffleEnabled: shuffleEnabled,
      volume: volume,
      duration: duration,
    );
  }

  @override
  Stream<BackendPlaybackEvent> get events => _eventsController.stream;

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration> get bufferedPositionStream => _bufferedController.stream;

  @override
  Stream<SystemMediaCommand> get systemCommands => _commandsController.stream;

  @override
  Future<void> dispose() async {
    _errorCheckTimer?.cancel();
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _mpris?.dispose();
    await _player?.dispose();
    await _eventsController.close();
    await _positionController.close();
    await _bufferedController.close();
    await _commandsController.close();
  }
}
