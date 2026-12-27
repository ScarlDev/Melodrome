import '../../core/config/app_constants.dart';
import '../models/server_info.dart';
import 'subsonic_auth.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticating,
  authenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.credentials,
    this.serverInfo,
    this.lastServerUrl = AppConstants.defaultServerUrl,
    this.errorMessage,
  });

  const AuthState.initializing()
      : this(status: AuthStatus.initializing);

  final AuthStatus status;
  final SubsonicCredentials? credentials;
  final ServerInfo? serverInfo;
  final String lastServerUrl;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && credentials != null;

  AuthState copyWith({
    AuthStatus? status,
    SubsonicCredentials? credentials,
    bool clearCredentials = false,
    ServerInfo? serverInfo,
    bool clearServerInfo = false,
    String? lastServerUrl,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      credentials: clearCredentials ? null : (credentials ?? this.credentials),
      serverInfo: clearServerInfo ? null : (serverInfo ?? this.serverInfo),
      lastServerUrl: lastServerUrl ?? this.lastServerUrl,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
