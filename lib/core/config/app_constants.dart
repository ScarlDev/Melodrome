/// Constantes globales de configuración, red y presupuesto de memoria.
abstract final class AppConstants {
  static const String appName = 'Melodrome';
  static const String defaultServerUrl = 'https://musica.houseoconnection.dev';

  // Parámetros obligatorios del protocolo OpenSubsonic / Subsonic 1.16.1
  static const String subsonicApiVersion = '1.16.1';
  static const String subsonicClientName = 'houseo-music';
  static const String subsonicResponseFormat = 'json';

  // Tamaños optimizados de carátulas solicitados a Navidrome
  static const int listCoverArtSize = 300;
  static const int playerCoverArtSize = 600;

  // Límite estricto de caché de imágenes en RAM (~50 MB / máx. 150 bitmaps)
  static const int maxImageCacheBytes = 50 * 1024 * 1024;
  static const int maxImageCacheCount = 150;

  // Timeouts de red conservadores
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 10);
}
