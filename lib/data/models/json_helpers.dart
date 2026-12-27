/// Utilidades defensivas para parsear JSON heterogéneo de Subsonic / OpenSubsonic.
abstract final class JsonHelpers {
  static String asString(Object? value, [String fallback = '']) {
    if (value == null) return fallback;
    if (value is String) return value;
    return value.toString();
  }

  static String? asNullableString(Object? value) {
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  static int asInt(Object? value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static int? asNullableInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static bool asBool(Object? value, [bool fallback = false]) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    return fallback;
  }

  static DateTime? asDateTime(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  /// Normaliza un campo JSON que puede venir como `null`, `List` o `Map` único.
  static List<T> parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic> item) mapper,
  ) {
    if (raw == null) return const [];
    if (raw is List) {
      final result = <T>[];
      for (final element in raw) {
        if (element is Map<String, dynamic>) {
          result.add(mapper(element));
        } else if (element is Map) {
          result.add(mapper(Map<String, dynamic>.from(element)));
        }
      }
      return List<T>.unmodifiable(result);
    }
    if (raw is Map<String, dynamic>) {
      return List<T>.unmodifiable([mapper(raw)]);
    }
    if (raw is Map) {
      return List<T>.unmodifiable([mapper(Map<String, dynamic>.from(raw))]);
    }
    return const [];
  }
}
