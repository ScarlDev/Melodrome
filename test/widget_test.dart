import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melodrome/audio/backends/audio_backend.dart';
import 'package:melodrome/audio/controller/player_controller.dart';
import 'package:melodrome/core/config/app_constants.dart';
import 'package:melodrome/core/performance/memory_tuning.dart';
import 'package:melodrome/core/storage/credentials_storage.dart';
import 'package:melodrome/data/auth/subsonic_auth.dart';
import 'package:melodrome/data/datasources/subsonic_api_client.dart';
import 'package:melodrome/data/models/album.dart';
import 'package:melodrome/data/models/playlist.dart';
import 'package:melodrome/data/models/search_results.dart';
import 'package:melodrome/data/models/track.dart';
import 'package:melodrome/data/repositories/media_cache_source.dart';
import 'package:melodrome/data/repositories/music_repository.dart';
import 'package:melodrome/main.dart';
import 'package:melodrome/presentation/providers/core_providers.dart';
import 'package:melodrome/presentation/screens/app_shell.dart';
import 'package:melodrome/presentation/theme/dominant_color_provider.dart';
import 'package:melodrome/presentation/theme/melodrome_theme.dart';
import 'package:melodrome/presentation/widgets/player_bars.dart';

class _StubMusicRepository extends MusicRepository {
  _StubMusicRepository()
      : super(
          apiClient: SubsonicApiClient(
            dio: Dio(),
            credentials: SubsonicAuth.createCredentials(
              serverUrl: AppConstants.defaultServerUrl,
              username: 'verdamen',
              password: 'test-password',
              customSalt: 'abcdef0123456789',
            ),
          ),
          cacheSource: const NoOpMediaCacheSource(),
        );

  static const sampleAlbum = AlbumSummary(
    id: 'al-1',
    name: 'Discovery',
    artist: 'Daft Punk',
    artistId: 'ar-1',
    songCount: 2,
    durationSeconds: 524,
    year: 2001,
  );

  static const sampleTracks = <Track>[
    Track(
      id: 'tr-1',
      title: 'One More Time',
      artist: 'Daft Punk',
      album: 'Discovery',
      albumId: 'al-1',
      durationSeconds: 320,
      suffix: 'flac',
      bitRate: 980,
    ),
    Track(
      id: 'tr-2',
      title: 'Aerodynamic',
      artist: 'Daft Punk',
      album: 'Discovery',
      albumId: 'al-1',
      durationSeconds: 207,
      suffix: 'flac',
      bitRate: 940,
    ),
  ];

  @override
  Future<HomeFeed> fetchHomeFeed({
    int sectionSize = 16,
    CancelToken? cancelToken,
  }) async {
    return const HomeFeed(
      recentAlbums: [sampleAlbum],
      newestAlbums: [sampleAlbum],
      frequentAlbums: [],
      randomAlbums: [],
    );
  }

  @override
  Future<List<PlaylistSummary>> fetchPlaylists({
    CancelToken? cancelToken,
  }) async {
    return const [
      PlaylistSummary(
        id: 'pl-1',
        name: 'Favoritas Nocturnas',
        songCount: 2,
        durationSeconds: 527,
      ),
    ];
  }

  @override
  Future<AlbumDetail> fetchAlbumDetail(
    String albumId, {
    CancelToken? cancelToken,
  }) async {
    // Simula latencia real de red y comprueba que el CancelToken NO se cancele.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (cancelToken?.isCancelled ?? false) {
      throw DioException.requestCancelled(
        requestOptions: RequestOptions(),
        reason: 'cancelled',
      );
    }
    return const AlbumDetail(
      summary: sampleAlbum,
      tracks: sampleTracks,
    );
  }

  @override
  Future<CatalogCollection> fetchFavorites({CancelToken? cancelToken}) async {
    return const CatalogCollection(tracks: sampleTracks);
  }

  @override
  Future<List<Track>> fetchAllSongs({
    int pageSize = 500,
    int offset = 0,
    CancelToken? cancelToken,
  }) async {
    return offset == 0 ? sampleTracks : const [];
  }

  @override
  Future<void> reportNowPlaying(String trackId) async {}

  @override
  Future<void> submitScrobble(String trackId, {DateTime? playedAt}) async {}

  @override
  String? listCoverArtUrl(String? coverArtId) => null;

  @override
  String? playerCoverArtUrl(String? coverArtId) => null;
}

void main() {
  testWidgets('Pantalla de Login precarga URL de Navidrome y limita ImageCache a 50 MB',
      (WidgetTester tester) async {
    MemoryTuning.configureImageCache();

    expect(
      PaintingBinding.instance.imageCache.maximumSizeBytes,
      AppConstants.maxImageCacheBytes,
    );
    expect(
      PaintingBinding.instance.imageCache.maximumSize,
      AppConstants.maxImageCacheCount,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          credentialsStorageProvider.overrideWithValue(
            InMemoryCredentialsStorage(),
          ),
        ],
        child: const MelodromeApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Melodrome'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, AppConstants.defaultServerUrl),
      findsOneWidget,
    );
  });

  testWidgets('Layout Escritorio (1280x800) muestra Sidebar, Inicio, Detalle y Barra inferior',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeAudio = FakeAudioBackend();
    addTearDown(fakeAudio.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioBackendProvider.overrideWithValue(fakeAudio),
          musicRepositoryProvider.overrideWithValue(_StubMusicRepository()),
        ],
        child: MaterialApp(
          theme: MelodromeTheme.buildDarkTheme(),
          home: const AppShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DesktopPlayerBar), findsOneWidget);
    expect(find.text('Tu Biblioteca'), findsOneWidget);
    expect(find.text('Favoritas Nocturnas'), findsOneWidget);
    expect(find.text('Discovery'), findsWidgets);

    // Abrir detalle del álbum y reproducir canción
    await tester.tap(find.text('Discovery').first);
    await tester.pumpAndSettle();

    expect(find.text('ÁLBUM'), findsOneWidget);
    expect(find.text('One More Time'), findsOneWidget);

    await tester.tap(find.text('One More Time'));
    await tester.pumpAndSettle();

    // La canción aparece ahora tanto en la lista como en la barra inferior fija
    expect(find.text('One More Time'), findsNWidgets(2));

    // Abrir el apartado "Canciones" desde la barra lateral
    await tester.tap(find.text('Canciones'));
    await tester.pumpAndSettle();

    expect(find.text('Aerodynamic'), findsOneWidget);
    expect(find.text('Reproducir (2)'), findsOneWidget);
  });

  testWidgets('Layout Android Móvil (390x844) muestra NavigationBar, MiniPlayer y FullScreenPlayer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeAudio = FakeAudioBackend();
    addTearDown(fakeAudio.dispose);

    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioBackendProvider.overrideWithValue(fakeAudio),
          musicRepositoryProvider.overrideWithValue(_StubMusicRepository()),
          dominantCoverColorProvider.overrideWith(
            (ref, _) async => MelodromeColors.elevated,
          ),
        ],
        child: MaterialApp(
          theme: MelodromeTheme.buildDarkTheme(),
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const AppShell();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(DesktopPlayerBar), findsNothing);

    await capturedRef
        .read(playerControllerProvider.notifier)
        .playTracks(_StubMusicRepository.sampleTracks);
    await tester.pumpAndSettle();

    expect(find.byType(MobileFloatingMiniPlayer), findsOneWidget);
    expect(find.text('One More Time'), findsOneWidget);

    // Tocar el mini-reproductor expande la hoja a pantalla completa
    await tester.tap(find.byType(MobileFloatingMiniPlayer));
    await tester.pumpAndSettle();

    expect(find.byType(FullScreenPlayerSheet), findsOneWidget);
    expect(find.text('REPRODUCIENDO DESDE ÁLBUM'), findsOneWidget);
  });

  testWidgets('Regresión: playAlbumById reproduce álbum con latencia y Espacio funciona en Buscar',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeAudio = FakeAudioBackend();
    addTearDown(fakeAudio.dispose);

    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioBackendProvider.overrideWithValue(fakeAudio),
          musicRepositoryProvider.overrideWithValue(_StubMusicRepository()),
        ],
        child: MaterialApp(
          theme: MelodromeTheme.buildDarkTheme(),
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const AppShell();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Reproducir álbum directamente (sin autodispose) con latencia de red simulada
    final playFuture = capturedRef
        .read(playerControllerProvider.notifier)
        .playAlbumById('al-1');
    await tester.pump(const Duration(milliseconds: 100));
    final ok = await playFuture;
    await tester.pumpAndSettle();

    expect(ok, isTrue);
    expect(capturedRef.read(playerControllerProvider).isPlaying, isTrue);
    expect(
      capturedRef.read(playerControllerProvider).currentTrack?.title,
      'One More Time',
    );

    // 2. Ir a Buscar, enfocar campo de texto y pulsar Espacio: no debe pausar la música
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    final searchField = find.byType(TextField);
    await tester.tap(searchField);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();

    expect(
      capturedRef.read(playerControllerProvider).isPlaying,
      isTrue,
      reason: 'Pulsar Espacio en el buscador NO debe pausar la reproducción',
    );
  });
}
