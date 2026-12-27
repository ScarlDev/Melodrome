/// Excepción tipada para errores de la API OpenSubsonic o de transporte HTTP.
class SubsonicException implements Exception {
  SubsonicException({
    required String message,
    this.subsonicCode,
    this.httpStatusCode,
    this.isNetworkError = false,
  }) : message = sanitizeSensitiveParams(message);

  final String message;
  final int? subsonicCode;
  final int? httpStatusCode;
  final bool isNetworkError;

  bool get isAuthError =>
      subsonicCode == 40 ||
      subsonicCode == 41 ||
      subsonicCode == 50 ||
      httpStatusCode == 401 ||
      httpStatusCode == 403;

  /// Redacta tokens (`t`), sales (`s`) o contraseñas (`p`) de cualquier cadena.
  static String sanitizeSensitiveParams(String input) {
    return input.replaceAllMapped(
      RegExp(r'([?&](?:t|s|p|password|token)=)[^&\s]+', caseSensitive: false),
      (match) => '${match.group(1)}***',
    );
  }

  factory SubsonicException.fromProtocolError({
    required int code,
    String? serverMessage,
  }) {
    final cleanMessage = switch (code) {
      10 => 'Falta un parámetro obligatorio en la petición al servidor.',
      20 => 'El cliente debe actualizarse para hablar con este servidor.',
      30 => 'El servidor Navidrome requiere una versión más reciente.',
      40 => 'Usuario o contraseña incorrectos.',
      41 => 'La autenticación por token no está habilitada para esta cuenta.',
      50 => 'Tu usuario no tiene permisos para realizar esta acción.',
      70 => 'El elemento solicitado no existe en el servidor.',
      _ => (serverMessage != null && serverMessage.trim().isNotEmpty)
          ? serverMessage.trim()
          : 'Error del servidor Subsonic (código $code).',
    };

    return SubsonicException(
      message: cleanMessage,
      subsonicCode: code,
    );
  }

  @override
  String toString() => 'SubsonicException(code: $subsonicCode, '
      'http: $httpStatusCode, network: $isNetworkError, message: $message)';
}
