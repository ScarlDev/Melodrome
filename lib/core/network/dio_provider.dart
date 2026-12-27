import 'package:dio/dio.dart';

import '../config/app_constants.dart';
import '../errors/subsonic_exception.dart';

/// Construye una instancia ligera de [Dio] con saneamiento de parámetros sensibles.
Dio createSubsonicDio() {
  final dio = Dio(
    BaseOptions(
      connectTimeout: AppConstants.connectTimeout,
      receiveTimeout: AppConstants.receiveTimeout,
      sendTimeout: AppConstants.sendTimeout,
      responseType: ResponseType.json,
      headers: const <String, String>{
        'Accept': 'application/json',
        'User-Agent': 'Melodrome/1.0 (${AppConstants.subsonicClientName})',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (DioException error, ErrorInterceptorHandler handler) {
        final safeMsg = SubsonicException.sanitizeSensitiveParams(
          error.message ?? 'Error de conexión HTTP',
        );
        handler.next(error.copyWith(message: safeMsg));
      },
    ),
  );

  return dio;
}
