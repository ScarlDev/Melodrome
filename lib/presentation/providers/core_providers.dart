import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/streaming_quality.dart';
import '../../core/errors/subsonic_exception.dart';
import '../../core/network/dio_provider.dart';
import '../../core/storage/credentials_storage.dart';
import '../../data/auth/auth_state.dart';
import '../../data/datasources/subsonic_api_client.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/media_cache_source.dart';
import '../../data/repositories/music_repository.dart';

final dioProvider = Provider<Dio>((ref) {
  final dio = createSubsonicDio();
  ref.onDispose(dio.close);
  return dio;
});

final credentialsStorageProvider = Provider<CredentialsStorage>((ref) {
  return const SecureCredentialsStorage();
});

final mediaCacheSourceProvider = Provider<MediaCacheSource>((ref) {
  return const NoOpMediaCacheSource();
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final dio = ref.watch(dioProvider);
  final storage = ref.watch(credentialsStorageProvider);
  return AuthRepository(
    storage: storage,
    probeClient: SubsonicApiClient(dio: dio),
  );
});

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_initializeSession);
    return const AuthState.initializing();
  }

  Future<void> _initializeSession() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final lastUrl = await repo.getLastServerUrl();
      final restored = await repo.restoreSession();
      if (restored != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          credentials: restored.credentials,
          serverInfo: restored.serverInfo,
          lastServerUrl: restored.credentials.serverUrl,
        );
      } else {
        state = AuthState(
          status: AuthStatus.unauthenticated,
          lastServerUrl: lastUrl,
        );
      }
    } catch (_) {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    state = state.copyWith(
      status: AuthStatus.authenticating,
      clearError: true,
    );

    final repo = ref.read(authRepositoryProvider);
    try {
      final session = await repo.login(
        serverUrl: serverUrl,
        username: username,
        password: password,
      );
      state = AuthState(
        status: AuthStatus.authenticated,
        credentials: session.credentials,
        serverInfo: session.serverInfo,
        lastServerUrl: session.credentials.serverUrl,
      );
      return true;
    } on FormatException catch (error) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: error.message,
      );
      return false;
    } on SubsonicException catch (error) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Error inesperado al iniciar sesión.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    final lastUrl = state.credentials?.serverUrl ?? state.lastServerUrl;
    await repo.logout();
    state = AuthState(
      status: AuthStatus.unauthenticated,
      lastServerUrl: lastUrl,
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class StreamingQualityNotifier extends Notifier<StreamingQualityConfig> {
  @override
  StreamingQualityConfig build() {
    Future.microtask(_loadSavedQuality);
    return const StreamingQualityConfig();
  }

  Future<void> _loadSavedQuality() async {
    final storage = ref.read(credentialsStorageProvider);
    try {
      state = await storage.readStreamingQuality();
    } catch (_) {
      // Mantiene los valores por defecto si el almacenamiento seguro aún no está disponible.
    }
  }

  Future<void> updateConfig(StreamingQualityConfig next) async {
    state = next;
    await ref.read(credentialsStorageProvider).saveStreamingQuality(next);
  }
}

final streamingQualityProvider =
    NotifierProvider<StreamingQualityNotifier, StreamingQualityConfig>(
      StreamingQualityNotifier.new,
    );

final subsonicApiClientProvider = Provider<SubsonicApiClient>((ref) {
  final dio = ref.watch(dioProvider);
  final credentials = ref.watch(
    authControllerProvider.select((s) => s.credentials),
  );
  return SubsonicApiClient(
    dio: dio,
    credentials: credentials,
  );
});

final musicRepositoryProvider = Provider<MusicRepository>((ref) {
  final apiClient = ref.watch(subsonicApiClientProvider);
  final cacheSource = ref.watch(mediaCacheSourceProvider);
  final quality = ref.watch(streamingQualityProvider);
  return MusicRepository(
    apiClient: apiClient,
    cacheSource: cacheSource,
    qualityConfig: quality,
  );
});
