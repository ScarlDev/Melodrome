import 'album.dart';
import 'artist.dart';
import 'json_helpers.dart';
import 'track.dart';

/// Resultado unificado para `/rest/search3.view` y `/rest/getStarred2.view`.
class CatalogCollection {
  const CatalogCollection({
    this.artists = const [],
    this.albums = const [],
    this.tracks = const [],
  });

  static const empty = CatalogCollection();

  final List<ArtistSummary> artists;
  final List<AlbumSummary> albums;
  final List<Track> tracks;

  bool get isEmpty => artists.isEmpty && albums.isEmpty && tracks.isEmpty;

  factory CatalogCollection.fromJson(Map<String, dynamic> json) {
    return CatalogCollection(
      artists: JsonHelpers.parseList<ArtistSummary>(
        json['artist'],
        ArtistSummary.fromJson,
      ),
      albums: JsonHelpers.parseList<AlbumSummary>(
        json['album'],
        AlbumSummary.fromJson,
      ),
      tracks: JsonHelpers.parseList<Track>(
        json['song'],
        Track.fromJson,
      ),
    );
  }
}
