import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../core/config/app_constants.dart';

/// Credenciales derivadas para OpenSubsonic: nunca almacena la contraseña en claro.
class SubsonicCredentials {
  const SubsonicCredentials({
    required this.serverUrl,
    required this.username,
    required this.token,
    required this.salt,
  });

  final String serverUrl;
  final String username;
  final String token;
  final String salt;

  /// Parámetros de consulta estándar OpenSubsonic 1.16.1.
  /// Nunca incluye `p` (contraseña en texto plano).
  Map<String, String> toAuthQueryParameters({bool includeJsonFormat = true}) {
    return <String, String>{
      'u': username,
      't': token,
      's': salt,
      'v': AppConstants.subsonicApiVersion,
      'c': AppConstants.subsonicClientName,
      if (includeJsonFormat) 'f': AppConstants.subsonicResponseFormat,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubsonicCredentials &&
          runtimeType == other.runtimeType &&
          serverUrl == other.serverUrl &&
          username == other.username &&
          token == other.token &&
          salt == other.salt;

  @override
  int get hashCode => Object.hash(serverUrl, username, token, salt);

  @override
  String toString() =>
      'SubsonicCredentials(serverUrl: $serverUrl, username: $username, token: ***, salt: ***)';
}

/// Utilidades criptográficas de autenticación OpenSubsonic (`t = md5(password + salt)`).
abstract final class SubsonicAuth {
  static final Random _secureRandom = Random.secure();

  /// Normaliza la URL base eliminando barras finales o sufijos `/rest` accidentales.
  static String normalizeServerUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('La URL del servidor no puede estar vacía.');
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) {
      throw const FormatException('La URL del servidor no es válida.');
    }

    var normalized = trimmed.replaceAll(RegExp(r'/+$'), '');
    if (normalized.endsWith('/rest')) {
      normalized = normalized.substring(0, normalized.length - 5);
    }
    return normalized;
  }

  /// Genera una sal criptográfica aleatoria codificada en hexadecimal (128 bits por defecto).
  static String generateSalt({int byteLength = 16}) {
    assert(byteLength >= 6, 'La sal debe tener al menos 6 bytes de entropía.');
    final buffer = StringBuffer();
    for (var i = 0; i < byteLength; i++) {
      final byte = _secureRandom.nextInt(256);
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Calcula `md5(utf8(password + salt))` en hexadecimal minúsculas según Subsonic 1.16.1.
  static String computeToken({
    required String password,
    required String salt,
  }) {
    final bytes = utf8.encode('$password$salt');
    return md5.convert(bytes).toString();
  }

  /// Deriva credenciales listas para almacenar/usar y descarta la contraseña original.
  static SubsonicCredentials createCredentials({
    required String serverUrl,
    required String username,
    required String password,
    String? customSalt,
  }) {
    final normalizedUrl = normalizeServerUrl(serverUrl);
    final cleanUser = username.trim();
    if (cleanUser.isEmpty) {
      throw const FormatException('El nombre de usuario es obligatorio.');
    }
    if (password.isEmpty) {
      throw const FormatException('La contraseña no puede estar vacía.');
    }

    final salt = (customSalt != null && customSalt.isNotEmpty)
        ? customSalt
        : generateSalt();
    final token = computeToken(password: password, salt: salt);

    return SubsonicCredentials(
      serverUrl: normalizedUrl,
      username: cleanUser,
      token: token,
      salt: salt,
    );
  }
}
