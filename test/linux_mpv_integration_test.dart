import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melodrome/audio/backends/linux_mpv_backend.dart';
import 'package:melodrome/audio/controller/player_controller.dart';
import 'package:melodrome/core/config/streaming_quality.dart';
import 'package:melodrome/data/auth/subsonic_auth.dart';
import 'package:melodrome/data/datasources/subsonic_api_client.dart';
import 'package:melodrome/data/models/track.dart';
import 'package:melodrome/data/repositories/media_cache_source.dart';
import 'package:melodrome/data/repositories/music_repository.dart';
import 'package:melodrome/presentation/providers/core_providers.dart';

/// Repositorio que resuelve las pistas contra un servidor HTTP local que imita
/// `/rest/stream.view` de Navidrome (con parámetros de consulta y Content-Type).
class _LocalHttpRepository extends MusicRepository {
  _LocalHttpRepository(this.baseUrl)
      : super(
          apiClient: SubsonicApiClient(
            dio: Dio(),
            credentials: SubsonicAuth.createCredentials(
              serverUrl: 'https://example.invalid',
              username: 'test',
              password: 'test',
              customSalt: '00112233',
            ),
          ),
          cacheSource: const NoOpMediaCacheSource(),
        );

  final String baseUrl;
  final List<String> scrobbles = [];

  @override
  Future<Uri> resolvePlayableTrackUri(
    String trackId, {
    StreamingQuality? overrideQuality,
  }) async {
    return Uri.parse('$baseUrl/rest/stream.view?id=$trackId&u=test&t=x&s=y');
  }

  @override
  String? playerCoverArtUrl(String? coverArtId) => null;

  @override
  Future<void> reportNowPlaying(String trackId) async {}

  @override
  Future<void> submitScrobble(String trackId, {DateTime? playedAt}) async {
    scrobbles.add(trackId);
  }
}

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('Condición no alcanzada en $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

void main() {
  final fixturesDir = Directory('test/fixtures');
  final canRun = Platform.isLinux &&
      File('/usr/lib64/libmpv.so.2').existsSync() &&
      fixturesDir.existsSync();

  late HttpServer server;
  late String baseUrl;

  setUpAll(() async {
    if (!canRun) return;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final id = request.uri.queryParameters['id'];
      final file = switch (id) {
        't1' => File('${fixturesDir.path}/tone1.flac'),
        't2' => File('${fixturesDir.path}/tone2.flac'),
        't3' => File('${fixturesDir.path}/tone3.opus'),
        _ => null,
      };
      if (file == null) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      final bytes = await file.readAsBytes();
      request.response.headers.contentType = id == 't3'
          ? ContentType('audio', 'ogg')
          : ContentType('audio', 'flac');
      request.response.contentLength = bytes.length;
      request.response.add(bytes);
      await request.response.close();
    });
  });

  tearDownAll(() async {
    if (canRun) await server.close(force: true);
  });

  test(
    'reproduce un álbum completo por HTTP con libmpv (FLAC con carátula + Opus)',
    () async {
      final backend = LinuxMpvAudioBackend();
      final repo = _LocalHttpRepository(baseUrl);
      final container = ProviderContainer(
        overrides: [
          audioBackendProvider.overrideWithValue(backend),
          musicRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await backend.dispose();
      });

      const album = <Track>[
        Track(id: 't1', title: 'Tono 1', artist: 'A', album: 'X', durationSeconds: 8),
        Track(id: 't2', title: 'Tono 2', artist: 'A', album: 'X', durationSeconds: 8),
        Track(id: 't3', title: 'Tono 3', artist: 'A', album: 'X', durationSeconds: 6),
      ];

      final errors = <String>[];
      container.listen(
        playerControllerProvider.select((s) => s.errorMessage),
        (_, next) {
          if (next != null) errors.add(next);
        },
      );

      final controller = container.read(playerControllerProvider.notifier);
      await controller.playTracks(album);

      await _waitUntil(() => container.read(playerControllerProvider).isPlaying);
      await _waitUntil(
        () => controller.currentPosition > const Duration(seconds: 1),
      );
      expect(container.read(playerControllerProvider).currentTrack?.id, 't1');

      // Salto a la siguiente pista del álbum.
      await controller.skipNext();
      await _waitUntil(
        () => container.read(playerControllerProvider).currentTrack?.id == 't2',
      );
      await _waitUntil(
        () => container.read(playerControllerProvider).isPlaying,
      );

      // Salto directo a la pista 3 (Opus) desde la cola.
      await controller.jumpToQueueIndex(2);
      await _waitUntil(
        () => container.read(playerControllerProvider).currentTrack?.id == 't3',
      );
      await _waitUntil(
        () => controller.currentPosition > const Duration(milliseconds: 800),
      );

      // Pausa y reanudación.
      await controller.pause();
      await _waitUntil(
        () => !container.read(playerControllerProvider).isPlaying,
      );
      await controller.play();
      await _waitUntil(
        () => container.read(playerControllerProvider).isPlaying,
      );

      expect(errors, isEmpty, reason: 'No debe haber errores de reproducción');
    },
    skip: canRun ? false : 'Requiere Linux con libmpv y fixtures',
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
