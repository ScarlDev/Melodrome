/// Perfiles de calidad y transcodificación soportados por Navidrome.
enum StreamingQuality {
  original(
    id: 'original',
    label: 'Original (Sin pérdida / Directo)',
    format: 'raw',
    maxBitRate: null,
  ),
  opus192(
    id: 'opus192',
    label: 'Opus 192 kbps (Alta calidad)',
    format: 'opus',
    maxBitRate: 192,
  ),
  opus128(
    id: 'opus128',
    label: 'Opus 128 kbps (Datos móviles)',
    format: 'opus',
    maxBitRate: 128,
  ),
  mp3320(
    id: 'mp3320',
    label: 'MP3 320 kbps (Compatibilidad)',
    format: 'mp3',
    maxBitRate: 320,
  );

  const StreamingQuality({
    required this.id,
    required this.label,
    required this.format,
    required this.maxBitRate,
  });

  final String id;
  final String label;
  final String format;
  final int? maxBitRate;

  bool get isOriginal => maxBitRate == null && format == 'raw';

  static StreamingQuality fromId(
    String? rawId, {
    StreamingQuality fallback = StreamingQuality.original,
  }) {
    if (rawId == null || rawId.isEmpty) return fallback;
    for (final value in StreamingQuality.values) {
      if (value.id == rawId) return value;
    }
    return fallback;
  }
}

/// Preferencias de calidad diferenciadas para Wi-Fi/Escritorio y Datos móviles.
class StreamingQualityConfig {
  const StreamingQualityConfig({
    this.wifiOrDesktopQuality = StreamingQuality.original,
    this.mobileDataQuality = StreamingQuality.opus128,
    this.useMobileProfile = false,
  });

  final StreamingQuality wifiOrDesktopQuality;
  final StreamingQuality mobileDataQuality;
  final bool useMobileProfile;

  StreamingQuality get activeQuality =>
      useMobileProfile ? mobileDataQuality : wifiOrDesktopQuality;

  StreamingQualityConfig copyWith({
    StreamingQuality? wifiOrDesktopQuality,
    StreamingQuality? mobileDataQuality,
    bool? useMobileProfile,
  }) {
    return StreamingQualityConfig(
      wifiOrDesktopQuality: wifiOrDesktopQuality ?? this.wifiOrDesktopQuality,
      mobileDataQuality: mobileDataQuality ?? this.mobileDataQuality,
      useMobileProfile: useMobileProfile ?? this.useMobileProfile,
    );
  }
}
