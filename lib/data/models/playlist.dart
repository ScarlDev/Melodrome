import 'json_helpers.dart';
import 'track.dart';

/// Resumen de playlist devuelto por `/rest/getPlaylists.view`.
class PlaylistSummary {
  const PlaylistSummary({
    required this.id,
    required this.name,
    this.comment,
    this.owner,
    this.isPublic = false,
    this.songCount = 0,
    this.durationSeconds = 0,
    this.coverArtId,
  });

  final String id;
  final String name;
  final String? comment;
  final String? owner;
  final bool isPublic;
  final int songCount;
  final int durationSeconds;
  final String? coverArtId;

  Duration get duration => Duration(seconds: durationSeconds);

  factory PlaylistSummary.fromJson(Map<String, dynamic> json) {
    return PlaylistSummary(
      id: JsonHelpers.asString(json['id']),
      name: JsonHelpers.asString(json['name'], 'Playlist'),
      comment: JsonHelpers.asNullableString(json['comment']),
      owner: JsonHelpers.asNullableString(json['owner']),
      isPublic: JsonHelpers.asBool(json['public']),
      songCount: JsonHelpers.asInt(json['songCount']),
      durationSeconds: JsonHelpers.asInt(json['duration']),
      coverArtId: JsonHelpers.asNullableString(json['coverArt']) ??
          JsonHelpers.asNullableString(json['id']),
    );
  }
}

/// Detalle de playlist con sus pistas devuelto por `/rest/getPlaylist.view`.
class PlaylistDetail {
  const PlaylistDetail({
    required this.summary,
    required this.tracks,
  });

  final PlaylistSummary summary;
  final List<Track> tracks;

  factory PlaylistDetail.fromJson(Map<String, dynamic> json) {
    return PlaylistDetail(
      summary: PlaylistSummary.fromJson(json),
      tracks: JsonHelpers.parseList<Track>(json['entry'], Track.fromJson),
    );
  }
}
