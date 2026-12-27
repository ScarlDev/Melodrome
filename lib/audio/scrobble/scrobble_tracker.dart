import 'dart:async';

import '../../data/models/track.dart';

/// Gestiona el registro de reproducción en Navidrome (`/rest/scrobble.view`):
/// 1. `submission=false` ("Reproduciendo ahora") tras 2 s de escucha estable.
/// 2. `submission=true` (scrobble definitivo) al escuchar >= 50 % de la pista
///    o >= 4 minutos (regla estándar OpenSubsonic / Last.fm para pistas >= 30 s).
class ScrobbleTracker {
  ScrobbleTracker({
    required this.onNowPlaying,
    required this.onSubmitScrobble,
    this.nowPlayingDelay = const Duration(seconds: 2),
  });

  final Future<void> Function(String trackId) onNowPlaying;
  final Future<void> Function(String trackId, DateTime startedAt)
      onSubmitScrobble;
  final Duration nowPlayingDelay;

  String? _activeTrackId;
  Duration _trackDuration = Duration.zero;
  DateTime _startedAt = DateTime.now().toUtc();
  Duration? _lastPosition;
  Duration _accumulatedListening = Duration.zero;
  bool _nowPlayingSent = false;
  bool _scrobbled = false;
  Timer? _nowPlayingTimer;

  void onTrackChanged(Track? track, {required bool isPlaying}) {
    final nextId = track?.id;
    if (nextId == _activeTrackId) {
      if (isPlaying && !_nowPlayingSent && nextId != null) {
        _scheduleNowPlaying(nextId);
      } else if (!isPlaying) {
        _nowPlayingTimer?.cancel();
      }
      return;
    }

    _nowPlayingTimer?.cancel();
    _activeTrackId = nextId;
    _trackDuration = track?.duration ?? Duration.zero;
    _startedAt = DateTime.now().toUtc();
    _lastPosition = null;
    _accumulatedListening = Duration.zero;
    _nowPlayingSent = false;
    _scrobbled = false;

    if (nextId != null && isPlaying) {
      _scheduleNowPlaying(nextId);
    }
  }

  void updateResolvedDuration(Duration duration) {
    if (duration > Duration.zero) {
      _trackDuration = duration;
    }
  }

  void onPlayStateChanged({required bool isPlaying}) {
    final id = _activeTrackId;
    if (id == null) return;
    if (isPlaying) {
      if (!_nowPlayingSent) {
        _scheduleNowPlaying(id);
      }
    } else {
      _nowPlayingTimer?.cancel();
      _lastPosition = null;
    }
  }

  void onPositionUpdate(Duration position, {required bool isPlaying}) {
    final id = _activeTrackId;
    if (id == null || !isPlaying || _scrobbled) {
      _lastPosition = position;
      return;
    }

    final prev = _lastPosition;
    _lastPosition = position;
    if (prev == null) return;

    final delta = position - prev;
    // Solo acumula avance continuo real (ignora saltos manuales de seek > 5 s).
    if (delta > Duration.zero && delta <= const Duration(seconds: 5)) {
      _accumulatedListening += delta;
      _evaluateScrobbleThreshold(id);
    }
  }

  void onTrackCompleted() {
    final id = _activeTrackId;
    if (id == null || _scrobbled) return;
    if (_accumulatedListening >= const Duration(seconds: 15)) {
      _triggerScrobble(id);
    }
  }

  void _scheduleNowPlaying(String trackId) {
    _nowPlayingTimer?.cancel();
    _nowPlayingTimer = Timer(nowPlayingDelay, () {
      if (_activeTrackId == trackId && !_nowPlayingSent) {
        _nowPlayingSent = true;
        unawaited(_safeCall(() => onNowPlaying(trackId)));
      }
    });
  }

  void _evaluateScrobbleThreshold(String trackId) {
    if (_scrobbled) return;
    final totalSecs = _trackDuration.inSeconds;

    if (totalSecs > 0 && totalSecs < 30) {
      return;
    }

    final Duration threshold;
    if (totalSecs >= 30) {
      final half = Duration(seconds: totalSecs ~/ 2);
      const fourMinutes = Duration(minutes: 4);
      threshold = half < fourMinutes ? half : fourMinutes;
    } else {
      // Si el servidor no envió duración previa, requiere al menos 60 s reales.
      threshold = const Duration(seconds: 60);
    }

    if (_accumulatedListening >= threshold) {
      _triggerScrobble(trackId);
    }
  }

  void _triggerScrobble(String trackId) {
    if (_scrobbled) return;
    _scrobbled = true;
    final started = _startedAt;
    unawaited(_safeCall(() => onSubmitScrobble(trackId, started)));
  }

  Future<void> _safeCall(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Fallos de red en scrobbling nunca deben interrumpir la reproducción.
    }
  }

  void dispose() {
    _nowPlayingTimer?.cancel();
  }
}
