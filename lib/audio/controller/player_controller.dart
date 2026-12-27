import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/streaming_quality.dart';
import '../../core/logging/app_logger.dart';
import '../../data/models/track.dart';
import '../../data/repositories/music_repository.dart';
import '../../presentation/providers/core_providers.dart';
import '../backends/android_just_audio_backend.dart';
import '../backends/audio_backend.dart';
import '../backends/linux_mpv_backend.dart';
import '../models/playback_models.dart';
import '../scrobble/scrobble_tracker.dart';

/// Proveedor del backend nativo según la plataforma anfitriona (sobrescribible en tests).
final audioBackendProvider = Provider<AudioBackend>((ref) {
  final AudioBackend backend;
  if (Platform.isAndroid) {
    backend = AndroidJustAudioBackend();
  } else {
    backend = LinuxMpvAudioBackend(
      onMprisLoopChanged: (mode) async {
        ref.read(playerControllerProvider.notifier).syncExternalRepeatMode(mode);
      },
      onMprisShuffleChanged: (enabled) async {
        await ref.read(playerControllerProvider.notifier).setShuffle(enabled);
      },
      onMprisVolumeChanged: (volume) async {
        ref.read(playerControllerProvider.notifier).syncExternalVolume(volume);
      },
    );
  }
  ref.onDispose(backend.dispose);
  return backend;
});

/// Flujo de posición de reproducción (~4 Hz) aislado para la barra de progreso.
final playbackPositionStreamProvider = StreamProvider<Duration>((ref) {
  final backend = ref.watch(audioBackendProvider);
  return backend.positionStream;
});

/// Flujo de buffer descargado aislado para el indicador secundario de progreso.
final playbackBufferedStreamProvider = StreamProvider<Duration>((ref) {
  final backend = ref.watch(audioBackendProvider);
  return backend.bufferedPositionStream;
});

/// Controlador unificado de audio: cola gapless, aleatorio consistente, repetir,
/// favoritos optimistas, scrobbling a Navidrome y reconexión ante fallos de red.
class PlayerController extends Notifier<PlaybackQueueState> {
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final Random _random = Random();

  List<Track> _unshuffledQueue = const [];
  List<ResolvedQueueItem> _resolvedQueue = const [];
  Duration _latestPosition = Duration.zero;
  int _networkRetryCount = 0;
  int _loadGeneration = 0;
  Timer? _retryTimer;
  ScrobbleTracker? _scrobbleTracker;

  AudioBackend get _backend => ref.read(audioBackendProvider);
  MusicRepository get _musicRepo => ref.read(musicRepositoryProvider);

  Duration get currentPosition => _latestPosition;

  @override
  PlaybackQueueState build() {
    final backend = ref.watch(audioBackendProvider);

    // Si el usuario cierra sesión, detenemos y limpiamos la cola.
    ref.listen(
      authControllerProvider.select((s) => s.isAuthenticated),
      (previous, isAuthenticated) {
        if (previous == true && !isAuthenticated) {
          unawaited(clearQueue());
        }
      },
    );

    // Si cambia el perfil de calidad activo, recargamos la cola manteniendo posición.
    ref.listen<StreamingQuality>(
      streamingQualityProvider.select((c) => c.activeQuality),
      (previous, next) {
        if (previous != null && previous != next && state.hasQueue) {
          unawaited(_reloadActiveQueueWithCurrentQuality());
        }
      },
    );

    _disposeInternal();
    _scrobbleTracker = ScrobbleTracker(
      onNowPlaying: (trackId) => _musicRepo.reportNowPlaying(trackId),
      onSubmitScrobble: (trackId, playedAt) =>
          _musicRepo.submitScrobble(trackId, playedAt: playedAt),
    );

    _subscriptions.addAll([
      backend.events.listen(_handleBackendEvent),
      backend.positionStream.listen((pos) {
        _latestPosition = pos;
        _scrobbleTracker?.onPositionUpdate(pos, isPlaying: state.isPlaying);
      }),
      backend.systemCommands.listen(_handleSystemCommand),
    ]);

    ref.onDispose(_disposeInternal);
    return const PlaybackQueueState();
  }

  /// Carga una lista de pistas y comienza reproducción inmediata *gapless*.
  Future<void> playTracks(
    List<Track> tracks, {
    int initialIndex = 0,
    bool? shuffle,
  }) async {
    if (tracks.isEmpty) return;

    _retryTimer?.cancel();
    _networkRetryCount = 0;

    final useShuffle = shuffle ?? state.shuffleEnabled;
    final clampedIndex = initialIndex.clamp(0, tracks.length - 1);
    _unshuffledQueue = List<Track>.unmodifiable(tracks);

    final List<Track> effectiveQueue;
    final int startIndex;

    if (useShuffle && tracks.length > 1) {
      final anchor = tracks[clampedIndex];
      final remaining = <Track>[
        for (var i = 0; i < tracks.length; i++)
          if (i != clampedIndex) tracks[i],
      ]..shuffle(_random);
      effectiveQueue = List<Track>.unmodifiable([anchor, ...remaining]);
      startIndex = 0;
    } else {
      effectiveQueue = _unshuffledQueue;
      startIndex = clampedIndex;
    }

    _latestPosition = Duration.zero;
    state = state.copyWith(
      queue: effectiveQueue,
      currentIndex: startIndex,
      shuffleEnabled: useShuffle,
      isBuffering: true,
      duration: effectiveQueue[startIndex].duration,
      clearError: true,
    );

    await _loadQueueIntoBackend(
      effectiveQueue,
      initialIndex: startIndex,
      initialPosition: Duration.zero,
      autoPlay: true,
    );
  }

  Future<void> playSingle(Track track) => playTracks([track]);

  /// Carga un álbum directamente desde el repositorio (sin depender de un provider
  /// `autoDispose` que podría cancelarse al instante) y comienza la reproducción.
  Future<bool> playAlbumById(String albumId, {bool? shuffle}) async {
    try {
      final detail = await _musicRepo.fetchAlbumDetail(albumId);
      if (detail.tracks.isEmpty) {
        AppLogger.warn('Álbum $albumId sin pistas reproducibles');
        return false;
      }
      await playTracks(detail.tracks, shuffle: shuffle);
      return true;
    } catch (error, stack) {
      AppLogger.error('Error al cargar álbum $albumId para reproducir', error, stack);
      return false;
    }
  }

  /// Inserta una pista justo después de la que está sonando ("Reproducir después").
  Future<void> playNext(Track track) async {
    if (!state.hasQueue) {
      await playSingle(track);
      return;
    }
    final insertAt = state.currentIndex + 1;
    final resolved = await _resolveItem(track);
    final updatedQueue = [...state.queue]..insert(insertAt, track);
    _unshuffledQueue = [..._unshuffledQueue, track];
    _resolvedQueue = [..._resolvedQueue]..insert(insertAt, resolved);

    state = state.copyWith(queue: List<Track>.unmodifiable(updatedQueue));
    await _backend.insertQueueItem(insertAt, resolved);
    _syncSystemMetadata();
  }

  /// Añade una pista al final de la cola actual.
  Future<void> addToQueue(Track track) async {
    if (!state.hasQueue) {
      await playSingle(track);
      return;
    }
    final insertAt = state.queue.length;
    final resolved = await _resolveItem(track);
    final updatedQueue = [...state.queue, track];
    _unshuffledQueue = [..._unshuffledQueue, track];
    _resolvedQueue = [..._resolvedQueue, resolved];

    state = state.copyWith(queue: List<Track>.unmodifiable(updatedQueue));
    await _backend.insertQueueItem(insertAt, resolved);
    _syncSystemMetadata();
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    _retryTimer?.cancel();
    _networkRetryCount = 0;
    _latestPosition = Duration.zero;

    state = state.copyWith(
      currentIndex: index,
      duration: state.queue[index].duration,
      clearError: true,
    );
    await _backend.seek(Duration.zero, index: index);
    if (!state.isPlaying) {
      await _backend.play();
    }
    _syncSystemMetadata();
  }

  /// Reordena la cola activa usando el índice final directo (`onReorderItem`).
  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= state.queue.length) return;
    final targetIndex = newIndex.clamp(0, state.queue.length - 1);
    if (oldIndex == targetIndex) return;

    final mutableQueue = [...state.queue];
    final movedTrack = mutableQueue.removeAt(oldIndex);
    mutableQueue.insert(targetIndex, movedTrack);

    final mutableResolved = [..._resolvedQueue];
    if (oldIndex < mutableResolved.length) {
      final movedResolved = mutableResolved.removeAt(oldIndex);
      mutableResolved.insert(
        targetIndex.clamp(0, mutableResolved.length),
        movedResolved,
      );
      _resolvedQueue = List<ResolvedQueueItem>.unmodifiable(mutableResolved);
    }

    var nextCurrent = state.currentIndex;
    if (state.currentIndex == oldIndex) {
      nextCurrent = targetIndex;
    } else if (oldIndex < state.currentIndex &&
        targetIndex >= state.currentIndex) {
      nextCurrent -= 1;
    } else if (oldIndex > state.currentIndex &&
        targetIndex <= state.currentIndex) {
      nextCurrent += 1;
    }

    state = state.copyWith(
      queue: List<Track>.unmodifiable(mutableQueue),
      currentIndex: nextCurrent,
    );
    if (!state.shuffleEnabled) {
      _unshuffledQueue = state.queue;
    }

    await _backend.moveQueueItem(oldIndex, targetIndex);
    _syncSystemMetadata();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= state.queue.length) return;
    if (state.queue.length == 1) {
      await clearQueue();
      return;
    }

    final removedTrack = state.queue[index];
    final mutableQueue = [...state.queue]..removeAt(index);
    final mutableResolved = [..._resolvedQueue];
    if (index < mutableResolved.length) {
      mutableResolved.removeAt(index);
      _resolvedQueue = List<ResolvedQueueItem>.unmodifiable(mutableResolved);
    }
    _unshuffledQueue = _unshuffledQueue
        .where((t) => t.id != removedTrack.id)
        .toList(growable: false);

    var nextCurrent = state.currentIndex;
    if (index < state.currentIndex) {
      nextCurrent -= 1;
    } else if (nextCurrent >= mutableQueue.length) {
      nextCurrent = mutableQueue.length - 1;
    }

    state = state.copyWith(
      queue: List<Track>.unmodifiable(mutableQueue),
      currentIndex: nextCurrent,
      duration: mutableQueue[nextCurrent].duration,
    );

    await _backend.removeQueueItemAt(index);
    _syncSystemMetadata();
  }

  Future<void> clearQueue() async {
    _retryTimer?.cancel();
    _networkRetryCount = 0;
    _unshuffledQueue = const [];
    _resolvedQueue = const [];
    _latestPosition = Duration.zero;
    _scrobbleTracker?.onTrackChanged(null, isPlaying: false);

    await _backend.stop();
    state = PlaybackQueueState(
      repeatMode: state.repeatMode,
      shuffleEnabled: state.shuffleEnabled,
      volume: state.volume,
    );
    _syncSystemMetadata();
  }

  Future<void> togglePlayPause() async {
    if (!state.hasQueue) return;
    if (state.errorMessage != null && !state.isPlaying) {
      await retryCurrentTrack();
      return;
    }
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    if (!state.hasQueue) return;
    state = state.copyWith(clearError: true);
    await _backend.play();
  }

  Future<void> pause() async {
    _retryTimer?.cancel();
    await _backend.pause();
  }

  Future<void> skipNext() async {
    if (!state.hasQueue) return;
    _retryTimer?.cancel();
    _networkRetryCount = 0;

    if (state.currentIndex < state.queue.length - 1) {
      await jumpToQueueIndex(state.currentIndex + 1);
    } else if (state.repeatMode == RepeatMode.all) {
      await jumpToQueueIndex(0);
    }
  }

  /// Comportamiento estilo Spotify: si han pasado > 3 s, rebobina a 0:00;
  /// de lo contrario salta a la pista anterior.
  Future<void> skipPrevious() async {
    if (!state.hasQueue) return;
    _retryTimer?.cancel();
    _networkRetryCount = 0;

    if (_latestPosition > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    if (state.currentIndex > 0) {
      await jumpToQueueIndex(state.currentIndex - 1);
    } else if (state.repeatMode == RepeatMode.all && state.queue.isNotEmpty) {
      await jumpToQueueIndex(state.queue.length - 1);
    } else {
      await seek(Duration.zero);
    }
  }

  Future<void> seek(Duration position) async {
    if (!state.hasQueue) return;
    final maxDur = state.duration;
    final clamped = (maxDur > Duration.zero && position > maxDur)
        ? maxDur
        : (position.isNegative ? Duration.zero : position);
    _latestPosition = clamped;
    await _backend.seek(clamped);
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    await _backend.setVolume(clamped);
    _syncSystemMetadata();
  }

  Future<void> cycleRepeatMode() => setRepeatMode(state.repeatMode.next);

  Future<void> setRepeatMode(RepeatMode mode) async {
    state = state.copyWith(repeatMode: mode);
    await _backend.setRepeatMode(mode);
    _syncSystemMetadata();
  }

  Future<void> toggleShuffle() => setShuffle(!state.shuffleEnabled);

  Future<void> setShuffle(bool enabled) async {
    if (state.shuffleEnabled == enabled) return;
    if (!state.hasQueue || state.queue.length <= 1) {
      state = state.copyWith(shuffleEnabled: enabled);
      _syncSystemMetadata();
      return;
    }

    final current = state.currentTrack!;
    final resumePos = _latestPosition;
    final wasPlaying = state.isPlaying;

    final List<Track> nextQueue;
    final int nextIndex;

    if (enabled) {
      final others = state.queue
          .where((t) => t.id != current.id)
          .toList(growable: true)
        ..shuffle(_random);
      nextQueue = List<Track>.unmodifiable([current, ...others]);
      nextIndex = 0;
    } else {
      final restored = _unshuffledQueue.isNotEmpty
          ? _unshuffledQueue
          : state.queue;
      final foundIdx = restored.indexWhere((t) => t.id == current.id);
      nextQueue = List<Track>.unmodifiable(restored);
      nextIndex = foundIdx >= 0 ? foundIdx : 0;
    }

    state = state.copyWith(
      queue: nextQueue,
      currentIndex: nextIndex,
      shuffleEnabled: enabled,
    );

    await _loadQueueIntoBackend(
      nextQueue,
      initialIndex: nextIndex,
      initialPosition: resumePos,
      autoPlay: wasPlaying,
    );
  }

  /// Marca o desmarca favorito (`/rest/star.view` o `/rest/unstar.view`) de forma optimista.
  Future<bool> toggleTrackFavorite(Track target) async {
    final desired = !target.isStarred;
    _applyStarredInLocalQueues(target.id, desired);

    try {
      await _musicRepo.setTrackStarred(target.id, starred: desired);
      return desired;
    } catch (_) {
      _applyStarredInLocalQueues(target.id, !desired);
      rethrow;
    }
  }

  /// Reintenta reproducir la pista actual conservando el segundo exacto tras un corte de red.
  Future<void> retryCurrentTrack() async {
    if (!state.hasQueue) return;
    final resumeAt = _latestPosition;
    state = state.copyWith(isBuffering: true, clearError: true);
    await _loadQueueIntoBackend(
      state.queue,
      initialIndex: state.currentIndex,
      initialPosition: resumeAt,
      autoPlay: true,
    );
  }

  void syncExternalRepeatMode(RepeatMode mode) {
    state = state.copyWith(repeatMode: mode);
  }

  void syncExternalVolume(double volume) {
    state = state.copyWith(volume: volume.clamp(0.0, 1.0));
  }

  void _applyStarredInLocalQueues(String trackId, bool starred) {
    if (state.queue.any((t) => t.id == trackId)) {
      state = state.copyWith(
        queue: List<Track>.unmodifiable(
          state.queue.map(
            (t) => t.id == trackId ? t.copyWith(isStarred: starred) : t,
          ),
        ),
      );
    }
    if (_unshuffledQueue.any((t) => t.id == trackId)) {
      _unshuffledQueue = List<Track>.unmodifiable(
        _unshuffledQueue.map(
          (t) => t.id == trackId ? t.copyWith(isStarred: starred) : t,
        ),
      );
    }
  }

  Future<ResolvedQueueItem> _resolveItem(Track track) async {
    final playableUri = await _musicRepo.resolvePlayableTrackUri(track.id);
    final artUrl = _musicRepo.playerCoverArtUrl(track.coverArtId);
    return ResolvedQueueItem(
      track: track,
      playableUri: playableUri,
      coverArtUrl: artUrl,
    );
  }

  Future<void> _loadQueueIntoBackend(
    List<Track> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    required bool autoPlay,
  }) async {
    final generation = ++_loadGeneration;
    try {
      final resolved = await Future.wait<ResolvedQueueItem>(
        tracks.map(_resolveItem),
      );
      if (generation != _loadGeneration) return;
      _resolvedQueue = List<ResolvedQueueItem>.unmodifiable(resolved);

      await _backend.setPlaylist(
        items: _resolvedQueue,
        initialIndex: initialIndex,
        initialPosition: initialPosition,
        autoPlay: autoPlay,
      );
      if (generation != _loadGeneration) return;

      await _backend.setRepeatMode(state.repeatMode);
      await _backend.setVolume(state.volume);

      _scrobbleTracker?.onTrackChanged(
        state.currentTrack,
        isPlaying: autoPlay,
      );
      _syncSystemMetadata();
    } catch (error, stack) {
      if (generation != _loadGeneration) return;
      AppLogger.error('Fallo al cargar cola en backend de audio', error, stack);
      state = state.copyWith(
        isPlaying: false,
        isBuffering: false,
        errorMessage: 'No se pudo iniciar el streaming desde Navidrome.',
      );
    }
  }

  Future<void> _reloadActiveQueueWithCurrentQuality() async {
    if (!state.hasQueue) return;
    await _loadQueueIntoBackend(
      state.queue,
      initialIndex: state.currentIndex,
      initialPosition: _latestPosition,
      autoPlay: state.isPlaying,
    );
  }

  void _handleBackendEvent(BackendPlaybackEvent event) {
    if (event.trackCompleted) {
      _scrobbleTracker?.onTrackCompleted();
    }

    var nextIndex = state.currentIndex;
    var nextDuration = state.duration;
    var trackChanged = false;

    if (event.currentIndex != null &&
        event.currentIndex! >= 0 &&
        event.currentIndex! < state.queue.length &&
        event.currentIndex != state.currentIndex) {
      nextIndex = event.currentIndex!;
      nextDuration = state.queue[nextIndex].duration;
      _latestPosition = Duration.zero;
      trackChanged = true;
    }

    if (event.duration != null && event.duration! > Duration.zero) {
      nextDuration = event.duration!;
      _scrobbleTracker?.updateResolvedDuration(nextDuration);
    }

    final nextPlaying = event.isPlaying ?? state.isPlaying;
    final nextBuffering =
        event.trackCompleted ? false : (event.isBuffering ?? state.isBuffering);

    if (event.errorMessage != null) {
      AppLogger.error('Backend de audio reportó error: ${event.errorMessage}');
      state = state.copyWith(
        isPlaying: false,
        isBuffering: false,
        errorMessage: event.errorMessage,
      );
      _scheduleAutomaticNetworkRetry();
      return;
    }

    if (nextPlaying) {
      _networkRetryCount = 0;
    }

    state = state.copyWith(
      currentIndex: nextIndex,
      isPlaying: nextPlaying,
      isBuffering: nextBuffering,
      duration: nextDuration,
      clearError: nextPlaying,
    );

    if (trackChanged) {
      _scrobbleTracker?.onTrackChanged(
        state.currentTrack,
        isPlaying: nextPlaying,
      );
    } else if (event.isPlaying != null) {
      _scrobbleTracker?.onPlayStateChanged(isPlaying: nextPlaying);
    }

    _syncSystemMetadata();
  }

  void _scheduleAutomaticNetworkRetry() {
    if (!state.hasQueue || _networkRetryCount >= 2) return;
    _retryTimer?.cancel();
    _networkRetryCount += 1;
    final backoff = Duration(milliseconds: 1500 * _networkRetryCount);
    _retryTimer = Timer(backoff, () {
      if (state.hasQueue && !state.isPlaying && state.errorMessage != null) {
        unawaited(retryCurrentTrack());
      }
    });
  }

  void _handleSystemCommand(SystemMediaCommand command) {
    switch (command) {
      case SystemMediaCommand.play:
        unawaited(play());
      case SystemMediaCommand.pause:
        unawaited(pause());
      case SystemMediaCommand.playPause:
        unawaited(togglePlayPause());
      case SystemMediaCommand.stop:
        unawaited(pause());
      case SystemMediaCommand.next:
        unawaited(skipNext());
      case SystemMediaCommand.previous:
        unawaited(skipPrevious());
    }
  }

  void _syncSystemMetadata() {
    final idx = state.currentIndex;
    final currentResolved =
        (idx >= 0 && idx < _resolvedQueue.length) ? _resolvedQueue[idx] : null;
    _backend.syncSystemMetadata(
      currentItem: currentResolved,
      isPlaying: state.isPlaying,
      hasQueue: state.hasQueue,
      canGoNext: state.canSkipNext,
      canGoPrevious: state.canSkipPrevious,
      repeatMode: state.repeatMode,
      shuffleEnabled: state.shuffleEnabled,
      volume: state.volume,
      duration: state.duration,
    );
  }

  void _disposeInternal() {
    _retryTimer?.cancel();
    _scrobbleTracker?.dispose();
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
  }
}

final playerControllerProvider =
    NotifierProvider<PlayerController, PlaybackQueueState>(
      PlayerController.new,
    );
