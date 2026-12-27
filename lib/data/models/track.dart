import 'json_helpers.dart';

/// Representación inmutable y ligera de una pista musical (`Child` en Subsonic).
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.artistId,
    this.albumId,
    this.coverArtId,
    this.durationSeconds = 0,
    this.bitRate,
    this.suffix,
    this.contentType,
    this.trackNumber,
    this.discNumber,
    this.year,
    this.sizeBytes,
    this.playCount = 0,
    this.starredAt,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String? artistId;
  final String? albumId;
  final String? coverArtId;
  final int durationSeconds;
  final int? bitRate;
  final String? suffix;
  final String? contentType;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final int? sizeBytes;
  final int playCount;
  final DateTime? starredAt;

  bool get isStarred => starredAt != null;

  Duration get duration => Duration(seconds: durationSeconds);

  /// Etiqueta corta de formato para la interfaz (ej. `FLAC · 980 kbps`).
  String get audioBadge {
    final ext = suffix?.toUpperCase();
    if (ext != null && bitRate != null && bitRate! > 0) {
      return '$ext · $bitRate kbps';
    }
    if (ext != null) return ext;
    return 'AUDIO';
  }

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: JsonHelpers.asString(json['id']),
      title: JsonHelpers.asString(json['title'], 'Pista sin título'),
      artist: JsonHelpers.asString(json['artist'], 'Artista desconocido'),
      album: JsonHelpers.asString(json['album'], 'Álbum desconocido'),
      artistId: JsonHelpers.asNullableString(json['artistId']),
      albumId: JsonHelpers.asNullableString(json['albumId']),
      coverArtId: JsonHelpers.asNullableString(json['coverArt']) ??
          JsonHelpers.asNullableString(json['albumId']) ??
          JsonHelpers.asNullableString(json['id']),
      durationSeconds: JsonHelpers.asInt(json['duration']),
      bitRate: JsonHelpers.asNullableInt(json['bitRate']),
      suffix: JsonHelpers.asNullableString(json['suffix']),
      contentType: JsonHelpers.asNullableString(json['contentType']),
      trackNumber: JsonHelpers.asNullableInt(json['track']),
      discNumber: JsonHelpers.asNullableInt(json['discNumber']),
      year: JsonHelpers.asNullableInt(json['year']),
      sizeBytes: JsonHelpers.asNullableInt(json['size']),
      playCount: JsonHelpers.asInt(json['playCount']),
      starredAt: JsonHelpers.asDateTime(json['starred']),
    );
  }

  Track copyWith({
    bool? isStarred,
    int? playCount,
  }) {
    final nextStarred = isStarred == null
        ? starredAt
        : (isStarred ? (starredAt ?? DateTime.now().toUtc()) : null);
    return Track(
      id: id,
      title: title,
      artist: artist,
      album: album,
      artistId: artistId,
      albumId: albumId,
      coverArtId: coverArtId,
      durationSeconds: durationSeconds,
      bitRate: bitRate,
      suffix: suffix,
      contentType: contentType,
      trackNumber: trackNumber,
      discNumber: discNumber,
      year: year,
      sizeBytes: sizeBytes,
      playCount: playCount ?? this.playCount,
      starredAt: nextStarred,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          isStarred == other.isStarred;

  @override
  int get hashCode => Object.hash(id, isStarred);
}
