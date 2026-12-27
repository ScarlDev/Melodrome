import 'json_helpers.dart';
import 'track.dart';

/// Tipos de listado soportados por `/rest/getAlbumList2.view`.
enum AlbumListType {
  recent('recent'),
  newest('newest'),
  frequent('frequent'),
  random('random'),
  starred('starred'),
  alphabeticalByName('alphabeticalByName'),
  alphabeticalByArtist('alphabeticalByArtist');

  const AlbumListType(this.apiValue);
  final String apiValue;
}

/// Resumen ligero de álbum (`AlbumID3`) para grillas y listas virtualizadas.
class AlbumSummary {
  const AlbumSummary({
    required this.id,
    required this.name,
    required this.artist,
    this.artistId,
    this.coverArtId,
    this.songCount = 0,
    this.durationSeconds = 0,
    this.year,
    this.genre,
    this.playCount = 0,
    this.starredAt,
  });

  final String id;
  final String name;
  final String artist;
  final String? artistId;
  final String? coverArtId;
  final int songCount;
  final int durationSeconds;
  final int? year;
  final String? genre;
  final int playCount;
  final DateTime? starredAt;

  bool get isStarred => starredAt != null;

  Duration get duration => Duration(seconds: durationSeconds);

  factory AlbumSummary.fromJson(Map<String, dynamic> json) {
    final name = JsonHelpers.asNullableString(json['name']) ??
        JsonHelpers.asNullableString(json['title']) ??
        'Álbum sin título';
    return AlbumSummary(
      id: JsonHelpers.asString(json['id']),
      name: name,
      artist: JsonHelpers.asString(json['artist'], 'Artista desconocido'),
      artistId: JsonHelpers.asNullableString(json['artistId']),
      coverArtId: JsonHelpers.asNullableString(json['coverArt']) ??
          JsonHelpers.asNullableString(json['id']),
      songCount: JsonHelpers.asInt(json['songCount']),
      durationSeconds: JsonHelpers.asInt(json['duration']),
      year: JsonHelpers.asNullableInt(json['year']),
      genre: JsonHelpers.asNullableString(json['genre']),
      playCount: JsonHelpers.asInt(json['playCount']),
      starredAt: JsonHelpers.asDateTime(json['starred']),
    );
  }

  AlbumSummary copyWith({bool? isStarred}) {
    final nextStarred = isStarred == null
        ? starredAt
        : (isStarred ? (starredAt ?? DateTime.now().toUtc()) : null);
    return AlbumSummary(
      id: id,
      name: name,
      artist: artist,
      artistId: artistId,
      coverArtId: coverArtId,
      songCount: songCount,
      durationSeconds: durationSeconds,
      year: year,
      genre: genre,
      playCount: playCount,
      starredAt: nextStarred,
    );
  }
}

/// Detalle completo de álbum devuelto por `/rest/getAlbum.view`.
class AlbumDetail {
  const AlbumDetail({
    required this.summary,
    required this.tracks,
  });

  final AlbumSummary summary;
  final List<Track> tracks;

  factory AlbumDetail.fromJson(Map<String, dynamic> json) {
    return AlbumDetail(
      summary: AlbumSummary.fromJson(json),
      tracks: JsonHelpers.parseList<Track>(json['song'], Track.fromJson),
    );
  }
}
