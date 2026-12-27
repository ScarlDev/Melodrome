import 'dart:convert';

import 'package:dio/dio.dart';

import '../../core/config/app_constants.dart';
import '../../core/config/streaming_quality.dart';
import '../../core/errors/subsonic_exception.dart';
import '../auth/subsonic_auth.dart';
import '../models/album.dart';
import '../models/artist.dart';
import '../models/json_helpers.dart';
import '../models/playlist.dart';
import '../models/search_results.dart';
import '../models/server_info.dart';
import '../models/track.dart';

/// Cliente HTTP completo para OpenSubsonic / Subsonic API 1.16.1 (Navidrome).
class SubsonicApiClient {
  const SubsonicApiClient({
    required this._dio,
    this.credentials,
  });

  final Dio _dio;
  final SubsonicCredentials? credentials;

  /// Verifica conectividad TLS/HTTP y presencia de un servidor OpenSubsonic/Navidrome
  /// mediante `/rest/ping.view` sin enviar credenciales.
  Future<ServerInfo> probeServer(
    String rawServerUrl, {
    CancelToken? cancelToken,
  }) async {
    final baseUrl = SubsonicAuth.normalizeServerUrl(rawServerUrl);
    final envelope = await _requestEnvelope(
      baseUrl: baseUrl,
      endpoint: 'ping.view',
      queryParameters: const <String, String>{
        'v': AppConstants.subsonicApiVersion,
        'c': AppConstants.subsonicClientName,
        'f': AppConstants.subsonicResponseFormat,
      },
      allowFailedStatus: true,
      cancelToken: cancelToken,
    );
    return ServerInfo.fromSubsonicEnvelope(envelope);
  }

  /// Verifica conectividad y validez del token con sal en `/rest/ping.view`.
  Future<ServerInfo> ping({
    SubsonicCredentials? credentialsOverride,
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials(credentialsOverride);
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'ping.view',
      queryParameters: creds.toAuthQueryParameters(),
      cancelToken: cancelToken,
    );
    return ServerInfo.fromSubsonicEnvelope(envelope);
  }

  /// Obtiene listas paginadas de álbumes (`/rest/getAlbumList2.view`).
  Future<List<AlbumSummary>> getAlbumList2({
    required AlbumListType type,
    int size = 20,
    int offset = 0,
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getAlbumList2.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'type': type.apiValue,
        'size': size,
        'offset': offset,
      },
      cancelToken: cancelToken,
    );
    final listNode = envelope['albumList2'];
    if (listNode is Map<String, dynamic>) {
      return JsonHelpers.parseList<AlbumSummary>(
        listNode['album'],
        AlbumSummary.fromJson,
      );
    }
    return const [];
  }

  /// Obtiene el detalle de un álbum y todas sus pistas (`/rest/getAlbum.view`).
  Future<AlbumDetail> getAlbum(
    String albumId, {
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getAlbum.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'id': albumId,
      },
      cancelToken: cancelToken,
    );
    final albumNode = envelope['album'];
    if (albumNode is! Map<String, dynamic>) {
      throw SubsonicException(message: 'Respuesta inválida al cargar el álbum.');
    }
    return AlbumDetail.fromJson(albumNode);
  }

  /// Obtiene el índice completo de artistas (`/rest/getArtists.view`).
  Future<List<ArtistSummary>> getArtists({CancelToken? cancelToken}) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getArtists.view',
      queryParameters: creds.toAuthQueryParameters(),
      cancelToken: cancelToken,
    );

    final artistsRoot = envelope['artists'];
    if (artistsRoot is! Map<String, dynamic>) return const [];

    final indexes = artistsRoot['index'];
    if (indexes is! List) return const [];

    final result = <ArtistSummary>[];
    for (final indexEntry in indexes) {
      if (indexEntry is Map<String, dynamic>) {
        result.addAll(
          JsonHelpers.parseList<ArtistSummary>(
            indexEntry['artist'],
            ArtistSummary.fromJson,
          ),
        );
      }
    }
    return List<ArtistSummary>.unmodifiable(result);
  }

  /// Obtiene el detalle de un artista y su discografía (`/rest/getArtist.view` + info).
  Future<ArtistDetail> getArtist(
    String artistId, {
    bool includeInfo = true,
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials();
    final futures = <Future<Map<String, dynamic>>>[
      _requestEnvelope(
        baseUrl: creds.serverUrl,
        endpoint: 'getArtist.view',
        queryParameters: <String, Object>{
          ...creds.toAuthQueryParameters(),
          'id': artistId,
        },
        cancelToken: cancelToken,
      ),
      if (includeInfo)
        _requestEnvelope(
          baseUrl: creds.serverUrl,
          endpoint: 'getArtistInfo2.view',
          queryParameters: <String, Object>{
            ...creds.toAuthQueryParameters(),
            'id': artistId,
          },
          cancelToken: cancelToken,
        ).catchError((_) => const <String, dynamic>{}),
    ];

    final responses = await Future.wait(futures);
    final artistNode = responses[0]['artist'];
    if (artistNode is! Map<String, dynamic>) {
      throw SubsonicException(
        message: 'Respuesta inválida al cargar el artista.',
      );
    }

    Map<String, dynamic>? infoNode;
    if (responses.length > 1) {
      final rawInfo = responses[1]['artistInfo2'];
      if (rawInfo is Map<String, dynamic>) {
        infoNode = rawInfo;
      }
    }

    return ArtistDetail.fromJson(artistNode, infoJson: infoNode);
  }

  /// Búsqueda global rápida de artistas, álbumes y canciones (`/rest/search3.view`).
  Future<CatalogCollection> search3(
    String query, {
    int artistCount = 12,
    int albumCount = 16,
    int songCount = 30,
    int artistOffset = 0,
    int albumOffset = 0,
    int songOffset = 0,
    CancelToken? cancelToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return CatalogCollection.empty;

    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'search3.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'query': trimmed,
        'artistCount': artistCount,
        'albumCount': albumCount,
        'songCount': songCount,
        'artistOffset': artistOffset,
        'albumOffset': albumOffset,
        'songOffset': songOffset,
      },
      cancelToken: cancelToken,
    );

    final node = envelope['searchResult3'];
    if (node is Map<String, dynamic>) {
      return CatalogCollection.fromJson(node);
    }
    return CatalogCollection.empty;
  }

  /// Lista todas las canciones de la biblioteca vía OpenSubsonic (`/rest/search3.view?query=`).
  Future<List<Track>> getAllSongs({
    int count = 500,
    int offset = 0,
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'search3.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'query': '',
        'artistCount': 0,
        'albumCount': 0,
        'songCount': count,
        'songOffset': offset,
      },
      cancelToken: cancelToken,
    );

    final node = envelope['searchResult3'];
    if (node is Map<String, dynamic>) {
      return JsonHelpers.parseList<Track>(node['song'], Track.fromJson);
    }
    return const [];
  }

  /// Obtiene favoritos del usuario (`/rest/getStarred2.view`).
  Future<CatalogCollection> getStarred2({CancelToken? cancelToken}) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getStarred2.view',
      queryParameters: creds.toAuthQueryParameters(),
      cancelToken: cancelToken,
    );
    final node = envelope['starred2'];
    if (node is Map<String, dynamic>) {
      return CatalogCollection.fromJson(node);
    }
    return CatalogCollection.empty;
  }

  /// Lista todas las playlists del usuario (`/rest/getPlaylists.view`).
  Future<List<PlaylistSummary>> getPlaylists({CancelToken? cancelToken}) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getPlaylists.view',
      queryParameters: creds.toAuthQueryParameters(),
      cancelToken: cancelToken,
    );
    final root = envelope['playlists'];
    if (root is Map<String, dynamic>) {
      return JsonHelpers.parseList<PlaylistSummary>(
        root['playlist'],
        PlaylistSummary.fromJson,
      );
    }
    return const [];
  }

  /// Obtiene el contenido completo de una playlist (`/rest/getPlaylist.view`).
  Future<PlaylistDetail> getPlaylist(
    String playlistId, {
    CancelToken? cancelToken,
  }) async {
    final creds = _requireCredentials();
    final envelope = await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'getPlaylist.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'id': playlistId,
      },
      cancelToken: cancelToken,
    );
    final node = envelope['playlist'];
    if (node is! Map<String, dynamic>) {
      throw SubsonicException(
        message: 'Respuesta inválida al cargar la playlist.',
      );
    }
    return PlaylistDetail.fromJson(node);
  }

  /// Marca como favorito canción, álbum o artista (`/rest/star.view`).
  Future<void> star({
    String? id,
    String? albumId,
    String? artistId,
  }) async {
    final creds = _requireCredentials();
    await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'star.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'id': ?id,
        'albumId': ?albumId,
        'artistId': ?artistId,
      },
    );
  }

  /// Desmarca como favorito canción, álbum o artista (`/rest/unstar.view`).
  Future<void> unstar({
    String? id,
    String? albumId,
    String? artistId,
  }) async {
    final creds = _requireCredentials();
    await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'unstar.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'id': ?id,
        'albumId': ?albumId,
        'artistId': ?artistId,
      },
    );
  }

  /// Registra reproducción actual (`submission=false`) o scrobble final (`submission=true`).
  Future<void> scrobble(
    String trackId, {
    required bool submission,
    DateTime? playedAt,
  }) async {
    final creds = _requireCredentials();
    await _requestEnvelope(
      baseUrl: creds.serverUrl,
      endpoint: 'scrobble.view',
      queryParameters: <String, Object>{
        ...creds.toAuthQueryParameters(),
        'id': trackId,
        'submission': submission.toString(),
        if (playedAt != null) 'time': playedAt.millisecondsSinceEpoch,
      },
    );
  }

  /// Genera URL determinística de carátula redimensionada (`size=300` listas, `size=600` player).
  String? buildCoverArtUrl(
    String? coverArtId, {
    int size = AppConstants.listCoverArtSize,
  }) {
    if (coverArtId == null || coverArtId.isEmpty) return null;
    final creds = credentials;
    if (creds == null) return null;

    final baseUri = Uri.parse('${creds.serverUrl}/rest/getCoverArt.view');
    return baseUri.replace(
      queryParameters: <String, String>{
        'id': coverArtId,
        'size': size.toString(),
        ...creds.toAuthQueryParameters(includeJsonFormat: false),
      },
    ).toString();
  }

  /// Genera URL de streaming o transcodificación (`/rest/stream.view`).
  Uri buildStreamUri(
    String trackId, {
    StreamingQuality quality = StreamingQuality.original,
  }) {
    final creds = _requireCredentials();
    final baseUri = Uri.parse('${creds.serverUrl}/rest/stream.view');
    return baseUri.replace(
      queryParameters: <String, String>{
        'id': trackId,
        'format': quality.format,
        if (quality.maxBitRate != null)
          'maxBitRate': quality.maxBitRate.toString(),
        if (!quality.isOriginal) 'estimateContentLength': 'true',
        ...creds.toAuthQueryParameters(includeJsonFormat: false),
      },
    );
  }

  /// Genera URL de descarga directa (`/rest/download.view`) para futura caché offline.
  Uri buildDownloadUri(String trackId) {
    final creds = _requireCredentials();
    final baseUri = Uri.parse('${creds.serverUrl}/rest/download.view');
    return baseUri.replace(
      queryParameters: <String, String>{
        'id': trackId,
        ...creds.toAuthQueryParameters(includeJsonFormat: false),
      },
    );
  }

  SubsonicCredentials _requireCredentials([SubsonicCredentials? override]) {
    final active = override ?? credentials;
    if (active == null) {
      throw SubsonicException(
        message: 'No hay una sesión iniciada.',
        subsonicCode: 40,
      );
    }
    return active;
  }

  Future<Map<String, dynamic>> _requestEnvelope({
    required String baseUrl,
    required String endpoint,
    required Map<String, Object> queryParameters,
    bool allowFailedStatus = false,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<Object>(
        '$baseUrl/rest/$endpoint',
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );

      final rawData = response.data;
      Map<String, dynamic>? root;
      if (rawData is Map<String, dynamic>) {
        root = rawData;
      } else if (rawData is String && rawData.isNotEmpty) {
        final decoded = jsonDecode(rawData);
        if (decoded is Map<String, dynamic>) {
          root = decoded;
        }
      }

      final envelope = root?['subsonic-response'];
      if (envelope is! Map<String, dynamic>) {
        throw SubsonicException(
          message:
              'El servidor no devolvió una respuesta OpenSubsonic válida.',
          httpStatusCode: response.statusCode,
        );
      }

      final status = JsonHelpers.asString(envelope['status']);
      if (status != 'ok' && !allowFailedStatus) {
        final errorNode = envelope['error'];
        if (errorNode is Map<String, dynamic>) {
          throw SubsonicException.fromProtocolError(
            code: JsonHelpers.asInt(errorNode['code']),
            serverMessage: JsonHelpers.asNullableString(errorNode['message']),
          );
        }
        throw SubsonicException(
          message: 'La operación en el servidor Navidrome falló.',
          httpStatusCode: response.statusCode,
        );
      }

      return envelope;
    } on SubsonicException {
      rethrow;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        rethrow;
      }
      final statusCode = error.response?.statusCode;
      final friendly = switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          'Tiempo de espera agotado al conectar con Navidrome.',
        DioExceptionType.badCertificate =>
          'Certificado TLS/HTTPS inválido en el servidor.',
        DioExceptionType.connectionError =>
          'No se pudo conectar al servidor. Verifica tu red o la URL.',
        _ => statusCode != null
            ? 'Error HTTP $statusCode desde el servidor.'
            : 'Error de red al comunicar con Navidrome.',
      };
      throw SubsonicException(
        message: friendly,
        httpStatusCode: statusCode,
        isNetworkError: true,
      );
    }
  }
}
