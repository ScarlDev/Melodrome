import 'dart:async';

import 'package:dbus/dbus.dart';

import '../../data/models/track.dart';
import '../models/playback_models.dart';

/// Callbacks invocados desde controles multimedia del escritorio Linux (MPRIS2).
class MprisCommandCallbacks {
  const MprisCommandCallbacks({
    required this.onPlay,
    required this.onPause,
    required this.onPlayPause,
    required this.onStop,
    required this.onNext,
    required this.onPrevious,
    required this.onSeekRelative,
    required this.onSetPosition,
    required this.onSetLoopStatus,
    required this.onSetShuffle,
    required this.onSetVolume,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onPlayPause;
  final Future<void> Function() onStop;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;
  final Future<void> Function(Duration offset) onSeekRelative;
  final Future<void> Function(Duration position) onSetPosition;
  final Future<void> Function(RepeatMode mode) onSetLoopStatus;
  final Future<void> Function(bool enabled) onSetShuffle;
  final Future<void> Function(double volume) onSetVolume;
}

/// Servidor ligero MPRIS v2.2 (`org.mpris.MediaPlayer2.melodrome`) sobre D-Bus.
/// Integra teclas multimedia, auriculares Bluetooth y el widget de audio de KDE/GNOME.
class LinuxMprisService {
  LinuxMprisService({required MprisCommandCallbacks callbacks})
      : _object = _MprisDBusObject(callbacks);

  static const String _busName = 'org.mpris.MediaPlayer2.melodrome';

  final _MprisDBusObject _object;
  DBusClient? _client;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    try {
      final client = DBusClient.session();
      await client.registerObject(_object);
      await client.requestName(
        _busName,
        flags: {DBusRequestNameFlag.replaceExisting},
      );
      _client = client;
      _started = true;
    } catch (_) {
      // Si el bus de sesión D-Bus no está disponible (ej. CI headless), continúa sin fallar.
      await _client?.close();
      _client = null;
      _started = false;
    }
  }

  void updatePlaybackSnapshot({
    required Track? track,
    required String? coverArtUrl,
    required bool isPlaying,
    required bool hasQueue,
    required bool canGoNext,
    required bool canGoPrevious,
    required RepeatMode repeatMode,
    required bool shuffleEnabled,
    required double volume,
    required Duration duration,
  }) {
    if (!_started) return;
    _object.updateSnapshot(
      track: track,
      coverArtUrl: coverArtUrl,
      isPlaying: isPlaying,
      hasQueue: hasQueue,
      canGoNext: canGoNext,
      canGoPrevious: canGoPrevious,
      repeatMode: repeatMode,
      shuffleEnabled: shuffleEnabled,
      volume: volume,
      duration: duration,
    );
  }

  void updatePosition(Duration position, {bool emitSeeked = false}) {
    if (!_started) return;
    _object.updatePosition(position, emitSeeked: emitSeeked);
  }

  Future<void> dispose() async {
    final client = _client;
    _client = null;
    _started = false;
    if (client != null) {
      try {
        await client.releaseName(_busName);
      } catch (_) {}
      try {
        await client.close();
      } catch (_) {}
    }
  }
}

class _MprisDBusObject extends DBusObject {
  _MprisDBusObject(this._callbacks)
      : super(DBusObjectPath('/org/mpris/MediaPlayer2'));

  static const String _rootIface = 'org.mpris.MediaPlayer2';
  static const String _playerIface = 'org.mpris.MediaPlayer2.Player';

  final MprisCommandCallbacks _callbacks;

  Track? _track;
  String? _coverArtUrl;
  bool _isPlaying = false;
  bool _hasQueue = false;
  bool _canGoNext = false;
  bool _canGoPrevious = false;
  RepeatMode _repeatMode = RepeatMode.off;
  bool _shuffle = false;
  double _volume = 1.0;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  String get _playbackStatus {
    if (!_hasQueue || _track == null) return 'Stopped';
    return _isPlaying ? 'Playing' : 'Paused';
  }

  String get _loopStatus => switch (_repeatMode) {
        RepeatMode.off => 'None',
        RepeatMode.one => 'Track',
        RepeatMode.all => 'Playlist',
      };

  DBusObjectPath _trackPath(String rawId) {
    final sanitized = rawId.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
    final safe = sanitized.isEmpty ? 'none' : sanitized;
    return DBusObjectPath('/dev/houseoconnection/melodrome/track/$safe');
  }

  DBusValue get _metadataDict {
    final track = _track;
    if (track == null) {
      return DBusDict.stringVariant(const <String, DBusValue>{});
    }
    final effectiveDuration =
        _duration.inMicroseconds > 0 ? _duration : track.duration;
    return DBusDict.stringVariant(<String, DBusValue>{
      'mpris:trackid': _trackPath(track.id),
      'mpris:length': DBusInt64(effectiveDuration.inMicroseconds),
      if (_coverArtUrl != null && _coverArtUrl!.isNotEmpty)
        'mpris:artUrl': DBusString(_coverArtUrl!),
      'xesam:title': DBusString(track.title),
      'xesam:album': DBusString(track.album),
      'xesam:artist': DBusArray.string([track.artist]),
      if (track.trackNumber != null)
        'xesam:trackNumber': DBusInt32(track.trackNumber!),
    });
  }

  void updatePosition(Duration position, {bool emitSeeked = false}) {
    _position = position;
    if (emitSeeked) {
      unawaited(
        emitSignal(_playerIface, 'Seeked', [DBusInt64(position.inMicroseconds)]),
      );
    }
  }

  void updateSnapshot({
    required Track? track,
    required String? coverArtUrl,
    required bool isPlaying,
    required bool hasQueue,
    required bool canGoNext,
    required bool canGoPrevious,
    required RepeatMode repeatMode,
    required bool shuffleEnabled,
    required double volume,
    required Duration duration,
  }) {
    _track = track;
    _coverArtUrl = coverArtUrl;
    _isPlaying = isPlaying;
    _hasQueue = hasQueue;
    _canGoNext = canGoNext;
    _canGoPrevious = canGoPrevious;
    _repeatMode = repeatMode;
    _shuffle = shuffleEnabled;
    _volume = volume;
    _duration = duration;

    unawaited(
      emitPropertiesChanged(
        _playerIface,
        changedProperties: <String, DBusValue>{
          'PlaybackStatus': DBusString(_playbackStatus),
          'LoopStatus': DBusString(_loopStatus),
          'Shuffle': DBusBoolean(_shuffle),
          'Volume': DBusDouble(_volume),
          'Metadata': _metadataDict,
          'CanGoNext': DBusBoolean(_canGoNext),
          'CanGoPrevious': DBusBoolean(_canGoPrevious),
          'CanPlay': DBusBoolean(_hasQueue),
          'CanPause': DBusBoolean(_hasQueue),
        },
      ),
    );
  }

  @override
  List<DBusIntrospectInterface> introspect() {
    return [
      DBusIntrospectInterface(
        _rootIface,
        methods: [
          DBusIntrospectMethod('Raise'),
          DBusIntrospectMethod('Quit'),
        ],
        properties: [
          DBusIntrospectProperty('CanQuit', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanRaise', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('HasTrackList', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('Identity', DBusSignature('s'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('DesktopEntry', DBusSignature('s'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('SupportedUriSchemes', DBusSignature('as'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('SupportedMimeTypes', DBusSignature('as'),
              access: DBusPropertyAccess.read),
        ],
      ),
      DBusIntrospectInterface(
        _playerIface,
        methods: [
          DBusIntrospectMethod('Next'),
          DBusIntrospectMethod('Previous'),
          DBusIntrospectMethod('Pause'),
          DBusIntrospectMethod('PlayPause'),
          DBusIntrospectMethod('Stop'),
          DBusIntrospectMethod('Play'),
          DBusIntrospectMethod(
            'Seek',
            args: [
              DBusIntrospectArgument(
                DBusSignature('x'),
                DBusArgumentDirection.in_,
                name: 'Offset',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'SetPosition',
            args: [
              DBusIntrospectArgument(
                DBusSignature('o'),
                DBusArgumentDirection.in_,
                name: 'TrackId',
              ),
              DBusIntrospectArgument(
                DBusSignature('x'),
                DBusArgumentDirection.in_,
                name: 'Position',
              ),
            ],
          ),
        ],
        signals: [
          DBusIntrospectSignal(
            'Seeked',
            args: [
              DBusIntrospectArgument(
                DBusSignature('x'),
                DBusArgumentDirection.out,
                name: 'Position',
              ),
            ],
          ),
        ],
        properties: [
          DBusIntrospectProperty('PlaybackStatus', DBusSignature('s'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('LoopStatus', DBusSignature('s'),
              access: DBusPropertyAccess.readwrite),
          DBusIntrospectProperty('Rate', DBusSignature('d'),
              access: DBusPropertyAccess.readwrite),
          DBusIntrospectProperty('Shuffle', DBusSignature('b'),
              access: DBusPropertyAccess.readwrite),
          DBusIntrospectProperty('Metadata', DBusSignature('a{sv}'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('Volume', DBusSignature('d'),
              access: DBusPropertyAccess.readwrite),
          DBusIntrospectProperty('Position', DBusSignature('x'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('MinimumRate', DBusSignature('d'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('MaximumRate', DBusSignature('d'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanGoNext', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanGoPrevious', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanPlay', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanPause', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanSeek', DBusSignature('b'),
              access: DBusPropertyAccess.read),
          DBusIntrospectProperty('CanControl', DBusSignature('b'),
              access: DBusPropertyAccess.read),
        ],
      ),
    ];
  }

  Map<String, DBusValue> get _rootProperties => <String, DBusValue>{
        'CanQuit': const DBusBoolean(false),
        'CanRaise': const DBusBoolean(false),
        'HasTrackList': const DBusBoolean(false),
        'Identity': const DBusString('Melodrome'),
        'DesktopEntry': const DBusString('dev.houseoconnection.melodrome'),
        'SupportedUriSchemes': DBusArray.string(['http', 'https', 'file']),
        'SupportedMimeTypes': DBusArray.string([
          'audio/flac',
          'audio/ogg',
          'audio/opus',
          'audio/mpeg',
          'audio/mp4',
          'audio/aac',
        ]),
      };

  Map<String, DBusValue> get _playerProperties => <String, DBusValue>{
        'PlaybackStatus': DBusString(_playbackStatus),
        'LoopStatus': DBusString(_loopStatus),
        'Rate': const DBusDouble(1.0),
        'Shuffle': DBusBoolean(_shuffle),
        'Metadata': _metadataDict,
        'Volume': DBusDouble(_volume),
        'Position': DBusInt64(_position.inMicroseconds),
        'MinimumRate': const DBusDouble(1.0),
        'MaximumRate': const DBusDouble(1.0),
        'CanGoNext': DBusBoolean(_canGoNext),
        'CanGoPrevious': DBusBoolean(_canGoPrevious),
        'CanPlay': DBusBoolean(_hasQueue),
        'CanPause': DBusBoolean(_hasQueue),
        'CanSeek': const DBusBoolean(true),
        'CanControl': const DBusBoolean(true),
      };

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    if (interface == _rootIface) {
      final prop = _rootProperties[name];
      if (prop != null) return DBusGetPropertyResponse(prop);
    } else if (interface == _playerIface) {
      final prop = _playerProperties[name];
      if (prop != null) return DBusGetPropertyResponse(prop);
    }
    return DBusMethodErrorResponse.unknownProperty();
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    if (interface == _rootIface) {
      return DBusGetAllPropertiesResponse(_rootProperties);
    }
    if (interface == _playerIface) {
      return DBusGetAllPropertiesResponse(_playerProperties);
    }
    return DBusMethodErrorResponse.unknownInterface();
  }

  @override
  Future<DBusMethodResponse> setProperty(
    String interface,
    String name,
    DBusValue value,
  ) async {
    if (interface != _playerIface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (name) {
      case 'LoopStatus':
        if (value is DBusString) {
          final mode = switch (value.value) {
            'Track' => RepeatMode.one,
            'Playlist' => RepeatMode.all,
            _ => RepeatMode.off,
          };
          await _callbacks.onSetLoopStatus(mode);
          return DBusMethodSuccessResponse();
        }
      case 'Shuffle':
        if (value is DBusBoolean) {
          await _callbacks.onSetShuffle(value.value);
          return DBusMethodSuccessResponse();
        }
      case 'Volume':
        if (value is DBusDouble) {
          await _callbacks.onSetVolume(value.value.clamp(0.0, 1.0));
          return DBusMethodSuccessResponse();
        }
      case 'Rate':
        return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownProperty();
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface == _rootIface) {
      if (methodCall.name == 'Raise' || methodCall.name == 'Quit') {
        return DBusMethodSuccessResponse();
      }
      return DBusMethodErrorResponse.unknownMethod();
    }

    if (methodCall.interface == _playerIface) {
      switch (methodCall.name) {
        case 'Play':
          await _callbacks.onPlay();
          return DBusMethodSuccessResponse();
        case 'Pause':
          await _callbacks.onPause();
          return DBusMethodSuccessResponse();
        case 'PlayPause':
          await _callbacks.onPlayPause();
          return DBusMethodSuccessResponse();
        case 'Stop':
          await _callbacks.onStop();
          return DBusMethodSuccessResponse();
        case 'Next':
          await _callbacks.onNext();
          return DBusMethodSuccessResponse();
        case 'Previous':
          await _callbacks.onPrevious();
          return DBusMethodSuccessResponse();
        case 'Seek':
          if (methodCall.values.isNotEmpty &&
              methodCall.values.first is DBusInt64) {
            final micros = (methodCall.values.first as DBusInt64).value;
            await _callbacks.onSeekRelative(Duration(microseconds: micros));
            return DBusMethodSuccessResponse();
          }
          return DBusMethodErrorResponse.invalidArgs();
        case 'SetPosition':
          if (methodCall.values.length >= 2 &&
              methodCall.values[1] is DBusInt64) {
            final micros = (methodCall.values[1] as DBusInt64).value;
            if (micros >= 0) {
              await _callbacks.onSetPosition(Duration(microseconds: micros));
            }
            return DBusMethodSuccessResponse();
          }
          return DBusMethodErrorResponse.invalidArgs();
      }
      return DBusMethodErrorResponse.unknownMethod();
    }

    return DBusMethodErrorResponse.unknownInterface();
  }
}
