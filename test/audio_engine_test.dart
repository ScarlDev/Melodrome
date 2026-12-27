import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melodrome/audio/backends/audio_backend.dart';
import 'package:melodrome/audio/controller/player_controller.dart';
import 'package:melodrome/audio/models/playback_models.dart';
import 'package:melodrome/audio/mpris/linux_mpris_service.dart';
import 'package:melodrome/audio/scrobble/scrobble_tracker.dart';
import 'package:melodrome/data/auth/subsonic_auth.dart';
import 'package:melodrome/data/datasources/subsonic_api_client.dart';
import 'package:melodrome/data/models/track.dart';
import 'package:melodrome/data/repositories/media_cache_source.dart';
import 'package:melodrome/data/repositories/music_repository.dart';
import 'package:melodrome/presentation/providers/core_providers.dart';

class _SilentMusicRepository extends MusicRepository {
  _SilentMusicRepository()
      : super(
          apiClient: SubsonicApiClient(
            dio: Dio(),
            credentials: SubsonicAuth.createCredentials(
              serverUrl: 'https://musica.houseoconnection.dev',
              username: 'verdamen',
              password: 'unit-test-password',
              customSalt: '0011223344556677',
            ),
          ),
          cacheSource: const NoOpMediaCacheSource(),
        );

  final List<String> nowPlayingLog = [];
  final List<String> scrobbledLog = [];

  @override
  Future<void> reportNowPlaying(String trackId) async {
    nowPlayingLog.add(trackId);
  }

  @override
  Future<void> submitScrobble(String trackId, {DateTime? playedAt}) async {
    scrobbledLog.add(trackId);
  }
}

void main() {
  const sampleTracks = <Track>[
    Track(
      id: 't1',
      title: 'Digital Love',
      artist: 'Daft Punk',
      album: 'Discovery',
      durationSeconds: 300,
    ),
    Track(
      id: 't2',
      title: 'Harder, Better, Faster, Stronger',
      artist: 'Daft Punk',
      album: 'Discovery',
      durationSeconds: 224,
    ),
    Track(
      id: 't3',
      title: 'Veridis Quo',
      artist: 'Daft Punk',
      album: 'Discovery',
      durationSeconds: 345,
    ),
    Track(
      id: 't4',
      title: 'Something About Us',
      artist: 'Daft Punk',
      album: 'Discovery',
      durationSeconds: 232,
    ),
  ];

  group('PlayerController (Cola gapless, reordenamiento, shuffle y red)', () {
    late FakeAudioBackend fakeBackend;
    late _SilentMusicRepository silentRepo;
    late ProviderContainer container;

    setUp(() {
      fakeBackend = FakeAudioBackend();
      silentRepo = _SilentMusicRepository();
      container = ProviderContainer(
        overrides: [
          audioBackendProvider.overrideWithValue(fakeBackend),
          musicRepositoryProvider.overrideWithValue(silentRepo),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await fakeBackend.dispose();
    });

    test('carga cola, soporta reordenamiento ReorderableListView y skipPrevious inteligente',
        () async {
      final controller = container.read(playerControllerProvider.notifier);
      await controller.playTracks(sampleTracks, initialIndex: 1);

      var state = container.read(playerControllerProvider);
      expect(state.isPlaying, isTrue);
      expect(state.currentTrack?.id, 't2');
      expect(state.queue.length, 4);

      // Si posición > 3 s, skipPrevious rebobina a 0:00 sin cambiar de pista
      fakeBackend.emitPositionForTest(const Duration(seconds: 12));
      await Future<void>.delayed(Duration.zero);
      await controller.skipPrevious();
      expect(container.read(playerControllerProvider).currentTrack?.id, 't2');
      expect(fakeBackend.position, Duration.zero);

      // Si posición <= 3 s, skipPrevious retrocede a la pista anterior ('t1')
      await controller.skipPrevious();
      expect(container.read(playerControllerProvider).currentTrack?.id, 't1');

      // Reordenar moviendo t4 (índice 3) a índice 0: t1 pasa a índice 1
      await controller.reorderQueue(3, 0);
      state = container.read(playerControllerProvider);
      expect(state.queue.map((t) => t.id).toList(), ['t4', 't1', 't2', 't3']);
      expect(state.currentTrack?.id, 't1');
      expect(state.currentIndex, 1);
    });

    test('shuffle ancla la pista actual en índice 0 y restaura orden original al desactivar',
        () async {
      final controller = container.read(playerControllerProvider.notifier);
      await controller.playTracks(sampleTracks, initialIndex: 2);
      expect(container.read(playerControllerProvider).currentTrack?.id, 't3');

      await controller.setShuffle(true);
      var state = container.read(playerControllerProvider);
      expect(state.shuffleEnabled, isTrue);
      expect(state.currentIndex, 0);
      expect(state.currentTrack?.id, 't3');
      expect(state.queue.length, 4);

      await controller.setShuffle(false);
      state = container.read(playerControllerProvider);
      expect(state.shuffleEnabled, isFalse);
      expect(state.queue.map((t) => t.id).toList(), ['t1', 't2', 't3', 't4']);
      expect(state.currentIndex, 2);
      expect(state.currentTrack?.id, 't3');
    });

    test('se recupera automáticamente de un corte de red conservando el segundo exacto',
        () async {
      final controller = container.read(playerControllerProvider.notifier);
      await controller.playTracks(sampleTracks, initialIndex: 0);
      fakeBackend.emitPositionForTest(const Duration(seconds: 48));
      await Future<void>.delayed(Duration.zero);

      fakeBackend.emitErrorForTest('Corte temporal de red');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(playerControllerProvider).isPlaying, isFalse);
      expect(container.read(playerControllerProvider).errorMessage, isNotNull);

      // Espera el primer reintento automático (1.5 s)
      await Future<void>.delayed(const Duration(milliseconds: 1700));
      final recovered = container.read(playerControllerProvider);
      expect(recovered.isPlaying, isTrue);
      expect(recovered.errorMessage, isNull);
      expect(fakeBackend.position, const Duration(seconds: 48));
    });
  });

  group('ScrobbleTracker (Reglas OpenSubsonic / Navidrome)', () {
    test('envía NowPlaying y registra scrobble al superar 50% ignorando saltos de seek',
        () async {
      final nowPlaying = <String>[];
      final scrobbled = <String>[];

      final tracker = ScrobbleTracker(
        nowPlayingDelay: const Duration(milliseconds: 20),
        onNowPlaying: (id) async => nowPlaying.add(id),
        onSubmitScrobble: (id, _) async => scrobbled.add(id),
      );

      const track = Track(
        id: 'tr-100',
        title: 'Giorgio by Moroder',
        artist: 'Daft Punk',
        album: 'RAM',
        durationSeconds: 60, // Umbral 50% = 30 s
      );

      tracker.onTrackChanged(track, isPlaying: true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(nowPlaying, ['tr-100']);
      expect(scrobbled, isEmpty);

      // Un salto brusco (seek manual de 0s a 55s) NO debe disparar scrobble falso
      tracker.onPositionUpdate(Duration.zero, isPlaying: true);
      tracker.onPositionUpdate(const Duration(seconds: 55), isPlaying: true);
      expect(scrobbled, isEmpty);

      // Avance continuo real de 30 s (10 ticks de 3 s) -> dispara scrobble una sola vez
      var pos = const Duration(seconds: 10);
      tracker.onPositionUpdate(pos, isPlaying: true);
      for (var i = 0; i < 10; i++) {
        pos += const Duration(seconds: 3);
        tracker.onPositionUpdate(pos, isPlaying: true);
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(scrobbled, ['tr-100']);

      tracker.dispose();
    });
  });

  group('LinuxMprisService (Integración D-Bus MPRIS2)', () {
    test('inicia, publica snapshot y libera el bus limpiamente sin fugas', () async {
      final mpris = LinuxMprisService(
        callbacks: MprisCommandCallbacks(
          onPlay: () async {},
          onPause: () async {},
          onPlayPause: () async {},
          onStop: () async {},
          onNext: () async {},
          onPrevious: () async {},
          onSeekRelative: (_) async {},
          onSetPosition: (_) async {},
          onSetLoopStatus: (_) async {},
          onSetShuffle: (_) async {},
          onSetVolume: (_) async {},
        ),
      );

      await mpris.start();
      mpris.updatePlaybackSnapshot(
        track: sampleTracks.first,
        coverArtUrl: 'https://musica.houseoconnection.dev/rest/getCoverArt.view?id=c1',
        isPlaying: true,
        hasQueue: true,
        canGoNext: true,
        canGoPrevious: false,
        repeatMode: RepeatMode.all,
        shuffleEnabled: false,
        volume: 0.85,
        duration: sampleTracks.first.duration,
      );
      mpris.updatePosition(const Duration(seconds: 15), emitSeeked: true);
      await mpris.dispose();
    });
  });
}
