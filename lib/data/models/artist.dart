import 'album.dart';
import 'json_helpers.dart';

/// Resumen ligero de artista (`ArtistID3`) para listas e índices.
class ArtistSummary {
  const ArtistSummary({
    required this.id,
    required this.name,
    this.coverArtId,
    this.artistImageUrl,
    this.albumCount = 0,
    this.starredAt,
  });

  final String id;
  final String name;
  final String? coverArtId;
  final String? artistImageUrl;
  final int albumCount;
  final DateTime? starredAt;

  bool get isStarred => starredAt != null;

  factory ArtistSummary.fromJson(Map<String, dynamic> json) {
    return ArtistSummary(
      id: JsonHelpers.asString(json['id']),
      name: JsonHelpers.asString(json['name'], 'Artista desconocido'),
      coverArtId: JsonHelpers.asNullableString(json['coverArt']) ??
          JsonHelpers.asNullableString(json['id']),
      artistImageUrl: JsonHelpers.asNullableString(json['artistImageUrl']),
      albumCount: JsonHelpers.asInt(json['albumCount']),
      starredAt: JsonHelpers.asDateTime(json['starred']),
    );
  }

  ArtistSummary copyWith({bool? isStarred}) {
    final nextStarred = isStarred == null
        ? starredAt
        : (isStarred ? (starredAt ?? DateTime.now().toUtc()) : null);
    return ArtistSummary(
      id: id,
      name: name,
      coverArtId: coverArtId,
      artistImageUrl: artistImageUrl,
      albumCount: albumCount,
      starredAt: nextStarred,
    );
  }
}

/// Detalle de artista devuelto por `/rest/getArtist.view` (+ `/rest/getArtistInfo2.view`).
class ArtistDetail {
  const ArtistDetail({
    required this.summary,
    required this.albums,
    this.biography,
    this.largeImageUrl,
  });

  final ArtistSummary summary;
  final List<AlbumSummary> albums;
  final String? biography;
  final String? largeImageUrl;

  factory ArtistDetail.fromJson(
    Map<String, dynamic> json, {
    Map<String, dynamic>? infoJson,
  }) {
    return ArtistDetail(
      summary: ArtistSummary.fromJson(json),
      albums: JsonHelpers.parseList<AlbumSummary>(
        json['album'],
        AlbumSummary.fromJson,
      ),
      biography: JsonHelpers.asNullableString(infoJson?['biography']),
      largeImageUrl: JsonHelpers.asNullableString(infoJson?['largeImageUrl']) ??
          JsonHelpers.asNullableString(json['artistImageUrl']),
    );
  }
}
