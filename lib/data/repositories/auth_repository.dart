import '../../core/errors/subsonic_exception.dart';
import '../../core/performance/memory_tuning.dart';
import '../../core/storage/credentials_storage.dart';
import '../auth/subsonic_auth.dart';
import '../datasources/subsonic_api_client.dart';
import '../models/server_info.dart';

/// Resultado de restauración o inicio de sesión verificado contra Navidrome.
class AuthenticatedSession {
  const AuthenticatedSession({
    required this.credentials,
    this.serverInfo,
  });

  final SubsonicCredentials credentials;
  final ServerInfo? serverInfo;
}

/// Gestiona login seguro (sal + MD5), verificación `/rest/ping.view` y cierre de sesión.
class AuthRepository {
  const AuthRepository({
    required this._storage,
    required this._probeClient,
  });

  final CredentialsStorage _storage;
  final SubsonicApiClient _probeClient;

  Future<String> getLastServerUrl() => _storage.readLastServerUrl();

  /// Restaura credenciales cifradas; si hay red verifica el token, pero no cierra
  /// la sesión si el fallo es únicamente temporal de conectividad.
  Future<AuthenticatedSession?> restoreSession() async {
    final saved = await _storage.readCredentials();
    if (saved == null) return null;

    try {
      final info = await _probeClient.ping(credentialsOverride: saved);
      return AuthenticatedSession(credentials: saved, serverInfo: info);
    } on SubsonicException catch (error) {
      if (error.isAuthError) {
        await _storage.clearCredentials(keepServerUrl: true);
        return null;
      }
      // Error temporal de red: conservamos la sesión local para reconexión fluida.
      return AuthenticatedSession(credentials: saved);
    }
  }

  /// Deriva `t = md5(password + salt)` con sal CSPRNG, verifica con `/rest/ping.view`
  /// y guarda en secure storage solo si el servidor responde `status == "ok"`.
  Future<AuthenticatedSession> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    final credentials = SubsonicAuth.createCredentials(
      serverUrl: serverUrl,
      username: username,
      password: password,
    );

    final info = await _probeClient.ping(credentialsOverride: credentials);
    await _storage.saveCredentials(credentials);

    return AuthenticatedSession(
      credentials: credentials,
      serverInfo: info,
    );
  }

  Future<void> logout() async {
    await _storage.clearCredentials(keepServerUrl: true);
    MemoryTuning.clearImageCache();
  }
}
