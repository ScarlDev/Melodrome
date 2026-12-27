import 'dart:async';

import '../models/playback_models.dart';

/// Acciones externas recibidas desde controles del sistema (MPRIS2 / Android MediaSession).
enum SystemMediaCommand {
  play,
  pause,
  playPause,
  stop,
  next,
  previous,
}

/// Contrato unificado para motores de audio nativos (Linux `libmpv` y Android `ExoPlayer`).
abstract interface class AudioBackend {
  Future<void> init();

  Future<void> setPlaylist({
    required List<ResolvedQueueItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  });

  Future<void> insertQueueItem(int index, ResolvedQueueItem item);
  Future<void> removeQueueItemAt(int index);
  Future<void> moveQueueItem(int oldIndex, int newIndex);

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position, {int? index});
  Future<void> skipToNext();
  Future<void> skipToPrevious();

  Future<void> setRepeatMode(RepeatMode mode);
  Future<void> setVolume(double volume);

  /// Sincroniza metadatos con el sistema operativo (MPRIS2 / notificación).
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
  });

  Stream<BackendPlaybackEvent> get events;
  Stream<Duration> get positionStream;
  Stream<Duration> get bufferedPositionStream;
  Stream<SystemMediaCommand> get systemCommands;

  Future<void> dispose();
}

/// Backend determinístico en memoria para pruebas unitarias y de widgets.
class FakeAudioBackend implements AudioBackend {
  final _eventsController = StreamController<BackendPlaybackEvent>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _bufferedController = StreamController<Duration>.broadcast();
  final _commandsController = StreamController<SystemMediaCommand>.broadcast();

  final List<ResolvedQueueItem> items = [];
  int currentIndex = -1;
  bool isPlaying = false;
  RepeatMode repeatMode = RepeatMode.off;
  double volume = 1.0;
  Duration position = Duration.zero;
  bool initialized = false;

  @override
  Future<void> init() async {
    initialized = true;
  }

  @override
  Future<void> setPlaylist({
    required List<ResolvedQueueItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    this.items
      ..clear()
      ..addAll(items);
    currentIndex = items.isEmpty
        ? -1
        : initialIndex.clamp(0, items.length - 1);
    position = initialPosition;
    isPlaying = autoPlay && items.isNotEmpty;
    final dur = currentIndex >= 0
        ? items[currentIndex].track.duration
        : Duration.zero;
    _eventsController.add(
      BackendPlaybackEvent(
        isPlaying: isPlaying,
        isBuffering: false,
        currentIndex: currentIndex,
        duration: dur,
      ),
    );
    _positionController.add(position);
  }

  @override
  Future<void> insertQueueItem(int index, ResolvedQueueItem item) async {
    final target = index.clamp(0, items.length);
    items.insert(target, item);
    if (target <= currentIndex) {
      currentIndex += 1;
    }
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index < 0 || index >= items.length) return;
    items.removeAt(index);
    if (items.isEmpty) {
      currentIndex = -1;
      isPlaying = false;
    } else if (index < currentIndex) {
      currentIndex -= 1;
    } else if (currentIndex >= items.length) {
      currentIndex = items.length - 1;
    }
    _eventsController.add(
      BackendPlaybackEvent(
        isPlaying: isPlaying,
        currentIndex: currentIndex,
      ),
    );
  }

  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    if (oldIndex < 0 ||
        oldIndex >= items.length ||
        newIndex < 0 ||
        newIndex >= items.length) {
      return;
    }
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    if (currentIndex == oldIndex) {
      currentIndex = newIndex;
    } else if (oldIndex < currentIndex && newIndex >= currentIndex) {
      currentIndex -= 1;
    } else if (oldIndex > currentIndex && newIndex <= currentIndex) {
      currentIndex += 1;
    }
  }

  @override
  Future<void> play() async {
    if (items.isEmpty) return;
    isPlaying = true;
    _eventsController.add(const BackendPlaybackEvent(isPlaying: true));
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    _eventsController.add(const BackendPlaybackEvent(isPlaying: false));
  }

  @override
  Future<void> stop() async {
    isPlaying = false;
    position = Duration.zero;
    _eventsController.add(const BackendPlaybackEvent(isPlaying: false));
    _positionController.add(position);
  }

  @override
  Future<void> seek(Duration position, {int? index}) async {
    if (index != null && index >= 0 && index < items.length) {
      currentIndex = index;
    }
    this.position = position;
    final dur = currentIndex >= 0
        ? items[currentIndex].track.duration
        : Duration.zero;
    _eventsController.add(
      BackendPlaybackEvent(
        currentIndex: currentIndex,
        duration: dur,
      ),
    );
    _positionController.add(position);
  }

  @override
  Future<void> skipToNext() async {
    if (items.isEmpty) return;
    if (currentIndex < items.length - 1) {
      await seek(Duration.zero, index: currentIndex + 1);
    } else if (repeatMode == RepeatMode.all) {
      await seek(Duration.zero, index: 0);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (items.isEmpty) return;
    if (currentIndex > 0) {
      await seek(Duration.zero, index: currentIndex - 1);
    } else if (repeatMode == RepeatMode.all) {
      await seek(Duration.zero, index: items.length - 1);
    } else {
      await seek(Duration.zero);
    }
  }

  @override
  Future<void> setRepeatMode(RepeatMode mode) async {
    repeatMode = mode;
  }

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume.clamp(0.0, 1.0);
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
  }) {}

  /// Utilidades exclusivas para tests de scrobbling y errores de red.
  void emitPositionForTest(Duration nextPosition) {
    position = nextPosition;
    _positionController.add(nextPosition);
  }

  void emitErrorForTest(String error) {
    _eventsController.add(
      BackendPlaybackEvent(
        isPlaying: false,
        isBuffering: false,
        errorMessage: error,
      ),
    );
  }

  void emitTrackCompletedForTest() {
    _eventsController.add(const BackendPlaybackEvent(trackCompleted: true));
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
    await _eventsController.close();
    await _positionController.close();
    await _bufferedController.close();
    await _commandsController.close();
  }
}
