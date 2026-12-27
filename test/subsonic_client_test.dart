import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melodrome/core/config/app_constants.dart';
import 'package:melodrome/core/config/streaming_quality.dart';
import 'package:melodrome/core/errors/subsonic_exception.dart';
import 'package:melodrome/data/auth/subsonic_auth.dart';
import 'package:melodrome/data/datasources/subsonic_api_client.dart';
import 'package:melodrome/data/models/album.dart';
import 'package:melodrome/data/models/playlist.dart';
import 'package:melodrome/data/models/search_results.dart';
import 'package:melodrome/data/models/server_info.dart';

void main() {
  group('SubsonicAuth (Sal + MD5 y Seguridad)', () {
    test('calcula vector oficial Subsonic md5(password + salt)', () {
      // Vector oficial de la documentación Subsonic API: md5("sesame" + "c19b2d")
      final token = SubsonicAuth.computeToken(
        password: 'sesame',
        salt: 'c19b2d',
      );
      expect(token, '26719a1196d2a940705a59634eb18eab');
    });

    test('genera sales criptográficas únicas de 32 caracteres hex (128 bits)', () {
      final s1 = SubsonicAuth.generateSalt();
      final s2 = SubsonicAuth.generateSalt();
      expect(s1.length, 32);
      expect(s2.length, 32);
      expect(s1, isNot(equals(s2)));
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(s1), isTrue);
    });

    test('normaliza URLs eliminando barras finales y sufijo /rest', () {
      expect(
        SubsonicAuth.normalizeServerUrl('https://musica.houseoconnection.dev/rest/'),
        'https://musica.houseoconnection.dev',
      );
      expect(
        SubsonicAuth.normalizeServerUrl('musica.houseoconnection.dev///'),
        'https://musica.houseoconnection.dev',
      );
    });

    test('nunca expone contraseña en parámetros de consulta ni en toString()', () {
      final creds = SubsonicAuth.createCredentials(
        serverUrl: AppConstants.defaultServerUrl,
        username: 'verdamen',
        password: 'SuperSecretPassword!42',
      );

      final params = creds.toAuthQueryParameters();
      expect(params['u'], 'verdamen');
      expect(params['v'], '1.16.1');
      expect(params['c'], 'houseo-music');
      expect(params['f'], 'json');
      expect(params.containsKey('p'), isFalse);
      expect(params.containsKey('password'), isFalse);
      expect(params.values.join('|').contains('SuperSecretPassword!42'), isFalse);
      expect(creds.toString().contains(creds.token), isFalse);
    });

    test('SubsonicException redacta tokens y sales de mensajes de error', () {
      final ex = SubsonicException(
        message:
            'GET https://musica.houseoconnection.dev/rest/ping.view?u=verdamen&t=abcdef123&s=998877&v=1.16.1',
      );
      expect(ex.message.contains('abcdef123'), isFalse);
      expect(ex.message.contains('998877'), isFalse);
      expect(ex.message.contains('t=***'), isTrue);
      expect(ex.message.contains('s=***'), isTrue);
    });
  });

  group('SubsonicApiClient URLs de streaming y carátulas', () {
    late SubsonicApiClient client;

    setUp(() {
      final creds = SubsonicAuth.createCredentials(
        serverUrl: 'https://musica.houseoconnection.dev',
        username: 'verdamen',
        password: 'test-only-not-real',
        customSalt: '0123456789abcdef',
      );
      client = SubsonicApiClient(dio: Dio(), credentials: creds);
    });

    test('construye URLs de carátulas con size=300 y size=600 sin f=json', () {
      final listUrl = Uri.parse(client.buildCoverArtUrl('al-101', size: 300)!);
      final playerUrl = Uri.parse(client.buildCoverArtUrl('al-101', size: 600)!);

      expect(listUrl.path, '/rest/getCoverArt.view');
      expect(listUrl.queryParameters['id'], 'al-101');
      expect(listUrl.queryParameters['size'], '300');
      expect(listUrl.queryParameters.containsKey('f'), isFalse);
      expect(playerUrl.queryParameters['size'], '600');
    });

    test('construye URL de streaming Original (raw) y transcodificada (Opus 128)', () {
      final rawUri = client.buildStreamUri(
        'tr-555',
        quality: StreamingQuality.original,
      );
      expect(rawUri.path, '/rest/stream.view');
      expect(rawUri.queryParameters['id'], 'tr-555');
      expect(rawUri.queryParameters['format'], 'raw');
      expect(rawUri.queryParameters.containsKey('maxBitRate'), isFalse);

      final opusUri = client.buildStreamUri(
        'tr-555',
        quality: StreamingQuality.opus128,
      );
      expect(opusUri.queryParameters['format'], 'opus');
      expect(opusUri.queryParameters['maxBitRate'], '128');
      expect(opusUri.queryParameters['estimateContentLength'], 'true');
    });
  });

  group('Modelos JSON OpenSubsonic 1.16.1', () {
    test('parsea ServerInfo, AlbumDetail, PlaylistDetail y CatalogCollection', () {
      final info = ServerInfo.fromSubsonicEnvelope(const <String, dynamic>{
        'status': 'ok',
        'version': '1.16.1',
        'type': 'navidrome',
        'serverVersion': '0.65.0',
        'openSubsonic': true,
      });
      expect(info.isOk, isTrue);
      expect(info.type, 'navidrome');
      expect(info.openSubsonic, isTrue);

      final album = AlbumDetail.fromJson(const <String, dynamic>{
        'id': 'al-1',
        'name': 'Random Access Memories',
        'artist': 'Daft Punk',
        'artistId': 'ar-1',
        'songCount': 2,
        'duration': 540,
        'year': 2013,
        'starred': '2026-12-22T10:00:00Z',
        'song': [
          {
            'id': 'tr-1',
            'title': 'Give Life Back to Music',
            'artist': 'Daft Punk',
            'album': 'Random Access Memories',
            'duration': 275,
            'suffix': 'flac',
            'bitRate': 960,
            'track': 1,
            'starred': '2026-12-22T10:00:00Z',
          },
        ],
      });
      expect(album.summary.isStarred, isTrue);
      expect(album.tracks.single.audioBadge, 'FLAC · 960 kbps');
      expect(album.tracks.single.isStarred, isTrue);

      final playlist = PlaylistDetail.fromJson(const <String, dynamic>{
        'id': 'pl-1',
        'name': 'Synthwave Nocturno',
        'songCount': 1,
        'duration': 210,
        'entry': {
          'id': 'tr-9',
          'title': 'Nightcall',
          'artist': 'Kavinsky',
          'album': 'OutRun',
          'duration': 258,
        },
      });
      expect(playlist.tracks.length, 1);
      expect(playlist.tracks.first.title, 'Nightcall');

      final search = CatalogCollection.fromJson(const <String, dynamic>{
        'artist': [
          {'id': 'ar-1', 'name': 'Daft Punk', 'albumCount': 4},
        ],
        'album': [
          {'id': 'al-1', 'name': 'Discovery', 'artist': 'Daft Punk'},
        ],
        'song': [
          {'id': 'tr-2', 'title': 'One More Time', 'artist': 'Daft Punk'},
        ],
      });
      expect(search.isEmpty, isFalse);
      expect(search.artists.single.name, 'Daft Punk');
      expect(search.albums.single.name, 'Discovery');
      expect(search.tracks.single.title, 'One More Time');
    });
  });
}
