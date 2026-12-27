import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/controller/player_controller.dart';
import '../../data/models/album.dart';
import '../../data/models/artist.dart';
import '../../data/models/playlist.dart';
import '../../data/models/search_results.dart';
import '../../data/models/track.dart';
import '../../data/repositories/music_repository.dart';
import 'core_providers.dart';

final homeFeedProvider = FutureProvider.autoDispose<HomeFeed>((ref) async {
  final cancelToken = CancelToken();
  ref.onDispose(cancelToken.cancel);
  final repo = ref.watch(musicRepositoryProvider);
  return repo.fetchHomeFeed(cancelToken: cancelToken);
});

final libraryAlbumsProvider =
    FutureProvider.autoDispose<List<AlbumSummary>>((ref) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);

      const pageSize = 250;
      final allAlbums = <AlbumSummary>[];
      var offset = 0;

      // Paginación completa para bibliotecas grandes (> 250 álbumes).
      while (offset < 5000) {
        final page = await repo.fetchAlbums(
          type: AlbumListType.alphabeticalByName,
          size: pageSize,
          offset: offset,
          cancelToken: cancelToken,
        );
        allAlbums.addAll(page);
        if (page.length < pageSize) break;
        offset += page.length;
      }

      return List<AlbumSummary>.unmodifiable(allAlbums);
    });

final libraryArtistsProvider =
    FutureProvider.autoDispose<List<ArtistSummary>>((ref) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchArtists(cancelToken: cancelToken);
    });

/// Carga paginada de todas las canciones de la biblioteca sin importar su álbum.
final librarySongsProvider =
    FutureProvider.autoDispose<List<Track>>((ref) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);

      const pageSize = 500;
      final allSongs = <Track>[];
      var offset = 0;

      while (offset < 20000) {
        final page = await repo.fetchAllSongs(
          pageSize: pageSize,
          offset: offset,
          cancelToken: cancelToken,
        );
        allSongs.addAll(page);
        if (page.length < pageSize) break;
        offset += page.length;
      }

      return List<Track>.unmodifiable(allSongs);
    });

final playlistsProvider =
    FutureProvider.autoDispose<List<PlaylistSummary>>((ref) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchPlaylists(cancelToken: cancelToken);
    });

final favoritesProvider =
    FutureProvider.autoDispose<CatalogCollection>((ref) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchFavorites(cancelToken: cancelToken);
    });

final albumDetailProvider =
    FutureProvider.autoDispose.family<AlbumDetail, String>((ref, albumId) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchAlbumDetail(albumId, cancelToken: cancelToken);
    });

final artistDetailProvider = FutureProvider.autoDispose
    .family<ArtistDetail, String>((ref, artistId) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchArtistDetail(artistId, cancelToken: cancelToken);
    });

final playlistDetailProvider = FutureProvider.autoDispose
    .family<PlaylistDetail, String>((ref, playlistId) async {
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final repo = ref.watch(musicRepositoryProvider);
      return repo.fetchPlaylistDetail(playlistId, cancelToken: cancelToken);
    });

/// Estado reactivo de la consulta de búsqueda global.
class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }

  void clear() {
    state = '';
  }
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

/// Búsqueda global en tiempo real (`/rest/search3.view`) con debounce de 280 ms
/// y cancelación automática de peticiones anteriores en vuelo.
final searchResultsProvider =
    FutureProvider.autoDispose<CatalogCollection>((ref) async {
      final query = ref.watch(searchQueryProvider).trim();
      if (query.isEmpty) {
        return CatalogCollection.empty;
      }

      var cancelled = false;
      final cancelToken = CancelToken();
      ref.onDispose(() {
        cancelled = true;
        cancelToken.cancel();
      });

      await Future<void>.delayed(const Duration(milliseconds: 280));
      if (cancelled) {
        return CatalogCollection.empty;
      }

      final repo = ref.watch(musicRepositoryProvider);
      return repo.search(query, cancelToken: cancelToken);
    });

/// Caché en memoria de cambios optimistas de favoritos (`star` / `unstar`)
/// para reflejar el estado al instante en todas las listas sin recargar pantallas.
class StarredOverridesNotifier extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() {
    ref.listen(
      authControllerProvider.select((s) => s.isAuthenticated),
      (prev, isAuth) {
        if (prev == true && !isAuth) {
          state = const {};
        }
      },
    );
    return const {};
  }

  bool resolveIsStarred(Track track) {
    return state[track.id] ?? track.isStarred;
  }

  Future<void> toggleTrack(Track track) async {
    final currentStarred = resolveIsStarred(track);
    final effectiveTrack = track.copyWith(isStarred: currentStarred);
    final nextStarred = !currentStarred;

    state = <String, bool>{...state, track.id: nextStarred};
    try {
      await ref
          .read(playerControllerProvider.notifier)
          .toggleTrackFavorite(effectiveTrack);
      ref.invalidate(favoritesProvider);
    } catch (_) {
      state = <String, bool>{...state, track.id: currentStarred};
      rethrow;
    }
  }
}

final starredOverridesProvider =
    NotifierProvider<StarredOverridesNotifier, Map<String, bool>>(
      StarredOverridesNotifier.new,
    );
