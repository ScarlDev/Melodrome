import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_constants.dart';
import '../providers/core_providers.dart';
import '../theme/melodrome_theme.dart';

/// Widget de carátula optimizado en RAM:
/// - Solicita `size=300` en listas/tarjetas y `size=600` en vistas grandes.
/// - Fija `cacheWidth`/`cacheHeight` al tamaño real en píxeles de pantalla.
class CoverArtImage extends ConsumerWidget {
  const CoverArtImage({
    super.key,
    required this.coverArtId,
    this.size = 56,
    this.borderRadius = 6,
    this.highResolution = false,
    this.fallbackIcon = Icons.music_note_rounded,
  });

  final String? coverArtId;
  final double size;
  final double borderRadius;
  final bool highResolution;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(musicRepositoryProvider);
    final url = highResolution
        ? repo.playerCoverArtUrl(coverArtId)
        : repo.listCoverArtUrl(coverArtId);

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final maxAllowed = highResolution
        ? AppConstants.playerCoverArtSize
        : AppConstants.listCoverArtSize;
    final targetDecodePx = (size * dpr).round().clamp(64, maxAllowed);

    final radius = BorderRadius.circular(borderRadius);

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: (url == null || url.isEmpty)
            ? _CoverPlaceholder(size: size, icon: fallbackIcon)
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: targetDecodePx,
                cacheHeight: targetDecodePx,
                filterQuality: FilterQuality.medium,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded || frame != null) {
                    return child;
                  }
                  return _CoverPlaceholder(size: size, icon: fallbackIcon);
                },
                errorBuilder: (context, error, stackTrace) {
                  return _CoverPlaceholder(size: size, icon: fallbackIcon);
                },
              ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({
    required this.size,
    required this.icon,
  });

  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2A2A2A),
            Color(0xFF1A1A1A),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: (size * 0.42).clamp(18.0, 64.0),
          color: MelodromeColors.textMuted,
        ),
      ),
    );
  }
}
