/// Punto de extensión para futura caché local y descargas offline (Fase posterior).
abstract interface class MediaCacheSource {
  /// Devuelve un `Uri` `file://` si la pista ya está descargada localmente, o `null`.
  Future<Uri?> resolveCachedTrack(String trackId);

  /// Indica si una pista está disponible sin conexión.
  Future<bool> isTrackCached(String trackId);
}

/// Implementación ligera por defecto (streaming directo sin ocupación de disco).
class NoOpMediaCacheSource implements MediaCacheSource {
  const NoOpMediaCacheSource();

  @override
  Future<Uri?> resolveCachedTrack(String trackId) async => null;

  @override
  Future<bool> isTrackCached(String trackId) async => false;
}
