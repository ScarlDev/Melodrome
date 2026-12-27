import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/auth/subsonic_auth.dart';
import '../config/app_constants.dart';
import '../config/streaming_quality.dart';

/// Contrato de persistencia cifrada de sesión y preferencias de red.
abstract interface class CredentialsStorage {
  Future<SubsonicCredentials?> readCredentials();
  Future<void> saveCredentials(SubsonicCredentials credentials);
  Future<void> clearCredentials({bool keepServerUrl = true});
  Future<String> readLastServerUrl();

  Future<StreamingQualityConfig> readStreamingQuality();
  Future<void> saveStreamingQuality(StreamingQualityConfig config);
}

/// Implementación nativa cifrada (`libsecret`/KWallet en Fedora, Keystore en Android).
class SecureCredentialsStorage implements CredentialsStorage {
  const SecureCredentialsStorage({
    this._storage = const FlutterSecureStorage(),
  });

  final FlutterSecureStorage _storage;

  static const String _keyServerUrl = 'melodrome.server_url';
  static const String _keyUsername = 'melodrome.username';
  static const String _keyAuthToken = 'melodrome.auth_token';
  static const String _keyAuthSalt = 'melodrome.auth_salt';
  static const String _keyWifiQuality = 'melodrome.wifi_quality';
  static const String _keyMobileQuality = 'melodrome.mobile_quality';
  static const String _keyUseMobileProfile = 'melodrome.use_mobile_profile';

  @override
  Future<SubsonicCredentials?> readCredentials() async {
    final values = await Future.wait<String?>([
      _storage.read(key: _keyServerUrl),
      _storage.read(key: _keyUsername),
      _storage.read(key: _keyAuthToken),
      _storage.read(key: _keyAuthSalt),
    ]);

    final serverUrl = values[0];
    final username = values[1];
    final token = values[2];
    final salt = values[3];

    if (serverUrl == null ||
        serverUrl.isEmpty ||
        username == null ||
        username.isEmpty ||
        token == null ||
        token.isEmpty ||
        salt == null ||
        salt.isEmpty) {
      return null;
    }

    return SubsonicCredentials(
      serverUrl: serverUrl,
      username: username,
      token: token,
      salt: salt,
    );
  }

  @override
  Future<void> saveCredentials(SubsonicCredentials credentials) async {
    await Future.wait<void>([
      _storage.write(key: _keyServerUrl, value: credentials.serverUrl),
      _storage.write(key: _keyUsername, value: credentials.username),
      _storage.write(key: _keyAuthToken, value: credentials.token),
      _storage.write(key: _keyAuthSalt, value: credentials.salt),
    ]);
  }

  @override
  Future<void> clearCredentials({bool keepServerUrl = true}) async {
    await Future.wait<void>([
      if (!keepServerUrl) _storage.delete(key: _keyServerUrl),
      _storage.delete(key: _keyUsername),
      _storage.delete(key: _keyAuthToken),
      _storage.delete(key: _keyAuthSalt),
    ]);
  }

  @override
  Future<String> readLastServerUrl() async {
    final saved = await _storage.read(key: _keyServerUrl);
    if (saved != null && saved.trim().isNotEmpty) {
      return saved.trim();
    }
    return AppConstants.defaultServerUrl;
  }

  @override
  Future<StreamingQualityConfig> readStreamingQuality() async {
    final values = await Future.wait<String?>([
      _storage.read(key: _keyWifiQuality),
      _storage.read(key: _keyMobileQuality),
      _storage.read(key: _keyUseMobileProfile),
    ]);

    return StreamingQualityConfig(
      wifiOrDesktopQuality: StreamingQuality.fromId(
        values[0],
        fallback: StreamingQuality.original,
      ),
      mobileDataQuality: StreamingQuality.fromId(
        values[1],
        fallback: StreamingQuality.opus128,
      ),
      useMobileProfile: values[2] == 'true',
    );
  }

  @override
  Future<void> saveStreamingQuality(StreamingQualityConfig config) async {
    await Future.wait<void>([
      _storage.write(
        key: _keyWifiQuality,
        value: config.wifiOrDesktopQuality.id,
      ),
      _storage.write(
        key: _keyMobileQuality,
        value: config.mobileDataQuality.id,
      ),
      _storage.write(
        key: _keyUseMobileProfile,
        value: config.useMobileProfile.toString(),
      ),
    ]);
  }
}

/// Almacenamiento en memoria para pruebas unitarias y entornos sin llavero.
class InMemoryCredentialsStorage implements CredentialsStorage {
  SubsonicCredentials? _credentials;
  String _lastServerUrl = AppConstants.defaultServerUrl;
  StreamingQualityConfig _quality = const StreamingQualityConfig();

  @override
  Future<SubsonicCredentials?> readCredentials() async => _credentials;

  @override
  Future<void> saveCredentials(SubsonicCredentials credentials) async {
    _credentials = credentials;
    _lastServerUrl = credentials.serverUrl;
  }

  @override
  Future<void> clearCredentials({bool keepServerUrl = true}) async {
    _credentials = null;
    if (!keepServerUrl) {
      _lastServerUrl = AppConstants.defaultServerUrl;
    }
  }

  @override
  Future<String> readLastServerUrl() async => _lastServerUrl;

  @override
  Future<StreamingQualityConfig> readStreamingQuality() async => _quality;

  @override
  Future<void> saveStreamingQuality(StreamingQualityConfig config) async {
    _quality = config;
  }
}
