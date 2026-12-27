import 'package:dio/dio.dart';

import '../../core/config/app_constants.dart';
import '../../core/config/streaming_quality.dart';
import '../datasources/subsonic_api_client.dart';
import '../models/album.dart';
import '../models/artist.dart';
import '../models/playlist.dart';
import '../models/search_results.dart';
import '../models/track.dart';
import 'media_cache_source.dart';

/// Contenido agregado para la pantalla de Inicio en una sola carga paralela.
class HomeFeed {
  const HomeFeed({
    required this.recentAlbums,
    required this.newestAlbums,
    required this.frequentAlbums,
    required this.randomAlbums,
  });

  final List<AlbumSummary> recentAlbums;
  final List<AlbumSummary> newestAlbums;
  final List<AlbumSummary> frequentAlbums;
  final List<AlbumSummary> randomAlbums;
}

/// Fachada de dominio para catálogo, búsqueda, favoritos, scrobbling y URLs de medios.
class MusicRepository {
  const MusicRepository({
    required this._apiClient,
    required this._cacheSource,
    this.qualityConfig = const StreamingQualityConfig(),
  });

  final SubsonicApiClient _apiClient;
  final MediaCacheSource _cacheSource;
  final StreamingQualityConfig qualityConfig;

  Future<HomeFeed> fetchHomeFeed({
    int sectionSize = 16,
    CancelToken? cancelToken,
  }) async {
    final results = await Future.wait<List<AlbumSummary>>([
      _apiClient.getAlbumList2(
        type: AlbumListType.recent,
        size: sectionSize,
        cancelToken: cancelToken,
      ),
      _apiClient.getAlbumList2(
        type: AlbumListType.newest,
        size: sectionSize,
        cancelToken: cancelToken,
      ),
      _apiClient.getAlbumList2(
        type: AlbumListType.frequent,
        size: sectionSize,
        cancelToken: cancelToken,
      ),
      _apiClient.getAlbumList2(
        type: AlbumListType.random,
        size: sectionSize,
        cancelToken: cancelToken,
      ),
    ]);

    return HomeFeed(
      recentAlbums: results[0],
      newestAlbums: results[1],
      frequentAlbums: results[2],
      randomAlbums: results[3],
    );
  }

  Future<List<AlbumSummary>> fetchAlbums({
    AlbumListType type = AlbumListType.alphabeticalByName,
    int size = 50,
    int offset = 0,
    CancelToken? cancelToken,
  }) {
    return _apiClient.getAlbumList2(
      type: type,
      size: size,
      offset: offset,
      cancelToken: cancelToken,
    );
  }

  Future<AlbumDetail> fetchAlbumDetail(
    String albumId, {
    CancelToken? cancelToken,
  }) {
    return _apiClient.getAlbum(albumId, cancelToken: cancelToken);
  }

  Future<List<ArtistSummary>> fetchArtists({CancelToken? cancelToken}) {
    return _apiClient.getArtists(cancelToken: cancelToken);
  }

  Future<ArtistDetail> fetchArtistDetail(
    String artistId, {
    CancelToken? cancelToken,
  }) {
    return _apiClient.getArtist(artistId, cancelToken: cancelToken);
  }

  Future<CatalogCollection> search(
    String query, {
    CancelToken? cancelToken,
  }) {
    return _apiClient.search3(query, cancelToken: cancelToken);
  }

  Future<List<Track>> fetchAllSongs({
    int pageSize = 500,
    int offset = 0,
    CancelToken? cancelToken,
  }) {
    return _apiClient.getAllSongs(
      count: pageSize,
      offset: offset,
      cancelToken: cancelToken,
    );
  }

  Future<CatalogCollection> fetchFavorites({CancelToken? cancelToken}) {
    return _apiClient.getStarred2(cancelToken: cancelToken);
  }

  Future<List<PlaylistSummary>> fetchPlaylists({CancelToken? cancelToken}) {
    return _apiClient.getPlaylists(cancelToken: cancelToken);
  }

  Future<PlaylistDetail> fetchPlaylistDetail(
    String playlistId, {
    CancelToken? cancelToken,
  }) {
    return _apiClient.getPlaylist(playlistId, cancelToken: cancelToken);
  }

  Future<void> setTrackStarred(String trackId, {required bool starred}) {
    return starred
        ? _apiClient.star(id: trackId)
        : _apiClient.unstar(id: trackId);
  }

  Future<void> setAlbumStarred(String albumId, {required bool starred}) {
    return starred
        ? _apiClient.star(albumId: albumId)
        : _apiClient.unstar(albumId: albumId);
  }

  Future<void> setArtistStarred(String artistId, {required bool starred}) {
    return starred
        ? _apiClient.star(artistId: artistId)
        : _apiClient.unstar(artistId: artistId);
  }

  Future<void> reportNowPlaying(String trackId) {
    return _apiClient.scrobble(trackId, submission: false);
  }

  Future<void> submitScrobble(String trackId, {DateTime? playedAt}) {
    return _apiClient.scrobble(
      trackId,
      submission: true,
      playedAt: playedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Resuelve primero un archivo local en caché (si existe) y si no, URL de streaming.
  Future<Uri> resolvePlayableTrackUri(
    String trackId, {
    StreamingQuality? overrideQuality,
  }) async {
    final cached = await _cacheSource.resolveCachedTrack(trackId);
    if (cached != null) return cached;

    return _apiClient.buildStreamUri(
      trackId,
      quality: overrideQuality ?? qualityConfig.activeQuality,
    );
  }

  String? listCoverArtUrl(String? coverArtId) {
    return _apiClient.buildCoverArtUrl(
      coverArtId,
      size: AppConstants.listCoverArtSize,
    );
  }

  String? playerCoverArtUrl(String? coverArtId) {
    return _apiClient.buildCoverArtUrl(
      coverArtId,
      size: AppConstants.playerCoverArtSize,
    );
  }
}
