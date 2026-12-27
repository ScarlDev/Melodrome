import '../../data/models/track.dart';

/// Modos de repetición estándar del reproductor.
enum RepeatMode {
  off,
  all,
  one;

  RepeatMode get next => switch (this) {
        RepeatMode.off => RepeatMode.all,
        RepeatMode.all => RepeatMode.one,
        RepeatMode.one => RepeatMode.off,
      };
}

/// Elemento de la cola con su URI de audio (caché local o streaming) ya resuelta.
class ResolvedQueueItem {
  const ResolvedQueueItem({
    required this.track,
    required this.playableUri,
    this.coverArtUrl,
  });

  final Track track;
  final Uri playableUri;
  final String? coverArtUrl;
}

/// Evento emitido por el backend nativo hacia el controlador unificado.
class BackendPlaybackEvent {
  const BackendPlaybackEvent({
    this.isPlaying,
    this.isBuffering,
    this.currentIndex,
    this.duration,
    this.trackCompleted = false,
    this.errorMessage,
  });

  final bool? isPlaying;
  final bool? isBuffering;
  final int? currentIndex;
  final Duration? duration;
  final bool trackCompleted;
  final String? errorMessage;
}

/// Estado reactivo principal de reproducción (sin `position` de alta frecuencia
/// para evitar reconstrucciones innecesarias en la interfaz).
class PlaybackQueueState {
  const PlaybackQueueState({
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isBuffering = false,
    this.repeatMode = RepeatMode.off,
    this.shuffleEnabled = false,
    this.volume = 1.0,
    this.duration = Duration.zero,
    this.errorMessage,
  });

  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isBuffering;
  final RepeatMode repeatMode;
  final bool shuffleEnabled;
  final double volume;
  final Duration duration;
  final String? errorMessage;

  bool get hasQueue =>
      queue.isNotEmpty && currentIndex >= 0 && currentIndex < queue.length;

  Track? get currentTrack => hasQueue ? queue[currentIndex] : null;

  bool get canSkipNext {
    if (!hasQueue) return false;
    if (repeatMode != RepeatMode.off) return true;
    return currentIndex < queue.length - 1;
  }

  bool get canSkipPrevious => hasQueue;

  PlaybackQueueState copyWith({
    List<Track>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isBuffering,
    RepeatMode? repeatMode,
    bool? shuffleEnabled,
    double? volume,
    Duration? duration,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaybackQueueState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      repeatMode: repeatMode ?? this.repeatMode,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      volume: volume ?? this.volume,
      duration: duration ?? this.duration,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
