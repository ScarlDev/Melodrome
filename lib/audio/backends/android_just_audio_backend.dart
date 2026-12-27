import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/painting.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/logging/app_logger.dart';
import '../models/playback_models.dart';
import 'audio_backend.dart';

/// Backend Android profesional basado en `just_audio` (ExoPlayer) + `audio_service`.
/// Soporta reproducción *gapless* en segundo plano con pantalla apagada, notificación
/// multimedia compacta, controles en pantalla de bloqueo y botones Bluetooth.
class AndroidJustAudioBackend implements AudioBackend {
  final _eventsController = StreamController<BackendPlaybackEvent>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _bufferedController = StreamController<Duration>.broadcast();
  final _commandsController = StreamController<SystemMediaCommand>.broadcast();

  final List<StreamSubscription<Object?>> _subscriptions = [];

  _MelodromeAndroidAudioHandler? _handler;
  bool _initialized = false;
  Future<void>? _initFuture;
  Duration _lastEmittedPosition = Duration.zero;

  @override
  Future<void> init() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInit().catchError((Object error, StackTrace stack) {
      _initFuture = null;
      AppLogger.error('Error inicializando AudioService en Android', error, stack);
      throw error;
    });
  }

  Future<void> _doInit() async {
    if (_initialized) return;

    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    final handler = await AudioService.init<_MelodromeAndroidAudioHandler>(
      builder: () => _MelodromeAndroidAudioHandler(
        onSystemCommand: _commandsController.add,
      ),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'dev.houseoconnection.melodrome.playback',
        androidNotificationChannelName: 'Melodrome Reproducción',
        androidNotificationChannelDescription:
            'Controles de reproducción de música en segundo plano',
        notificationColor: Color(0xFF1DB954),
        androidNotificationIcon: 'drawable/ic_stat_melodrome',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        artDownscaleWidth: 300,
        artDownscaleHeight: 300,
        preloadArtwork: false,
      ),
    );
    _handler = handler;

    final player = handler.player;
    _subscriptions.addAll([
      player.playingStream.listen((playing) {
        _eventsController.add(BackendPlaybackEvent(isPlaying: playing));
      }),
      player.processingStateStream.listen((procState) {
        final buffering = procState == ProcessingState.loading ||
            procState == ProcessingState.buffering;
        _eventsController.add(
          BackendPlaybackEvent(
            isBuffering: buffering,
            trackCompleted: procState == ProcessingState.completed,
          ),
        );
      }),
      player.currentIndexStream.listen((index) {
        if (index != null) {
          handler.syncCurrentMediaItem(index);
          _eventsController.add(BackendPlaybackEvent(currentIndex: index));
        }
      }),
      player.durationStream.listen((duration) {
        if (duration != null) {
          _eventsController.add(BackendPlaybackEvent(duration: duration));
        }
      }),
      player.positionStream.listen((position) {
        if ((position.inMilliseconds - _lastEmittedPosition.inMilliseconds)
                    .abs() >=
                220 ||
            position == Duration.zero) {
          _lastEmittedPosition = position;
          _positionController.add(position);
        }
      }),
      player.bufferedPositionStream.listen(_bufferedController.add),
      player.errorStream.listen((error) {
        AppLogger.error('ExoPlayer: ${error.code} ${error.message}');
        _eventsController.add(
          const BackendPlaybackEvent(
            isPlaying: false,
            isBuffering: false,
            errorMessage: 'Error de red o decodificación en ExoPlayer.',
          ),
        );
      }),
    ]);

    _initialized = true;
  }

  MediaItem _toMediaItem(ResolvedQueueItem item) {
    final track = item.track;
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      duration: track.durationSeconds > 0 ? track.duration : null,
      artUri: item.coverArtUrl != null ? Uri.tryParse(item.coverArtUrl!) : null,
    );
  }

  AudioSource _toAudioSource(ResolvedQueueItem item) {
    return AudioSource.uri(
      item.playableUri,
      tag: _toMediaItem(item),
    );
  }

  @override
  Future<void> setPlaylist({
    required List<ResolvedQueueItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    await init();
    final handler = _handler!;
    if (items.isEmpty) {
      await handler.clearPlaylist();
      return;
    }

    final safeIndex = initialIndex.clamp(0, items.length - 1);
    final mediaItems = items.map(_toMediaItem).toList(growable: false);
    final sources = items.map(_toAudioSource).toList(growable: false);

    await handler.setSources(
      sources: sources,
      mediaItems: mediaItems,
      initialIndex: safeIndex,
      initialPosition: initialPosition,
      autoPlay: autoPlay,
    );
  }

  @override
  Future<void> insertQueueItem(int index, ResolvedQueueItem item) async {
    await _handler?.insertItem(
      index: index,
      source: _toAudioSource(item),
      item: _toMediaItem(item),
    );
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    await _handler?.removeItemAt(index);
  }

  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    await _handler?.moveItem(oldIndex, newIndex);
  }

  @override
  Future<void> play() async {
    // En just_audio, `play()` no completa hasta que se pausa: no se espera.
    final player = _handler?.player;
    if (player != null) unawaited(player.play());
  }

  @override
  Future<void> pause() async {
    await _handler?.player.pause();
  }

  @override
  Future<void> stop() async {
    await _handler?.stop();
  }

  @override
  Future<void> seek(Duration position, {int? index}) async {
    await _handler?.player.seek(position, index: index);
    _lastEmittedPosition = position;
    _positionController.add(position);
  }

  @override
  Future<void> skipToNext() async {
    await _handler?.player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    await _handler?.player.seekToPrevious();
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    final loopMode = switch (mode) {
      RepeatMode.off => LoopMode.off,
      RepeatMode.all => LoopMode.all,
      RepeatMode.one => LoopMode.one,
    };
    await _handler?.player.setLoopMode(loopMode);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _handler?.player.setVolume(volume.clamp(0.0, 1.0));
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
    if (currentItem != null) {
      _handler?.updateActiveMediaItem(_toMediaItem(currentItem), duration);
    }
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
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _handler?.disposePlayer();
    await _eventsController.close();
    await _positionController.close();
    await _bufferedController.close();
    await _commandsController.close();
  }
}

class _MelodromeAndroidAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  _MelodromeAndroidAudioHandler({required this.onSystemCommand}) {
    _eventSub = player.playbackEventStream.listen(_broadcastPlaybackState);
  }

  final AudioPlayer player = AudioPlayer();
  final void Function(SystemMediaCommand command) onSystemCommand;
  late final StreamSubscription<PlaybackEvent> _eventSub;
  final List<MediaItem> _items = [];

  Future<void> setSources({
    required List<AudioSource> sources,
    required List<MediaItem> mediaItems,
    required int initialIndex,
    required Duration initialPosition,
    required bool autoPlay,
  }) async {
    _items
      ..clear()
      ..addAll(mediaItems);
    queue.add(List<MediaItem>.unmodifiable(_items));
    mediaItem.add(_items[initialIndex]);

    await player.setAudioSources(
      sources,
      initialIndex: initialIndex,
      initialPosition: initialPosition,
    );
    if (autoPlay) {
      unawaited(player.play());
    }
  }

  Future<void> clearPlaylist() async {
    _items.clear();
    queue.add(const []);
    mediaItem.add(null);
    await player.stop();
  }

  Future<void> insertItem({
    required int index,
    required AudioSource source,
    required MediaItem item,
  }) async {
    final target = index.clamp(0, _items.length);
    _items.insert(target, item);
    queue.add(List<MediaItem>.unmodifiable(_items));
    await player.insertAudioSource(target, source);
  }

  Future<void> removeItemAt(int index) async {
    if (index < 0 || index >= _items.length) return;
    _items.removeAt(index);
    queue.add(List<MediaItem>.unmodifiable(_items));
    await player.removeAudioSourceAt(index);
  }

  Future<void> moveItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= _items.length ||
        newIndex < 0 ||
        newIndex >= _items.length) {
      return;
    }
    final moved = _items.removeAt(oldIndex);
    _items.insert(newIndex, moved);
    queue.add(List<MediaItem>.unmodifiable(_items));
    await player.moveAudioSource(oldIndex, newIndex);
  }

  void syncCurrentMediaItem(int index) {
    if (index >= 0 && index < _items.length) {
      mediaItem.add(_items[index]);
    }
  }

  void updateActiveMediaItem(MediaItem item, Duration resolvedDuration) {
    final enriched = resolvedDuration > Duration.zero
        ? item.copyWith(duration: resolvedDuration)
        : item;
    mediaItem.add(enriched);
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }

  @override
  Future<void> play() async => onSystemCommand(SystemMediaCommand.play);

  @override
  Future<void> pause() async => onSystemCommand(SystemMediaCommand.pause);

  @override
  Future<void> stop() async {
    onSystemCommand(SystemMediaCommand.stop);
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async => onSystemCommand(SystemMediaCommand.next);

  @override
  Future<void> skipToPrevious() async =>
      onSystemCommand(SystemMediaCommand.previous);

  Future<void> disposePlayer() async {
    await _eventSub.cancel();
    await player.dispose();
  }
}
