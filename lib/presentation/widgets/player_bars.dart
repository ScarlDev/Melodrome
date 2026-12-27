import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../audio/controller/player_controller.dart';
import '../../audio/models/playback_models.dart';
import '../providers/catalog_providers.dart';
import '../providers/core_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/dominant_color_provider.dart';
import '../theme/melodrome_theme.dart';
import 'cover_art_image.dart';
import 'queue_view.dart';
import 'seek_bar.dart';

/// Barra fija inferior de reproducción para Escritorio (Fedora Linux).
class DesktopPlayerBar extends ConsumerWidget {
  const DesktopPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTrack = ref.watch(
      playerControllerProvider.select((s) => s.currentTrack),
    );
    final isPlaying = ref.watch(
      playerControllerProvider.select((s) => s.isPlaying),
    );
    final isBuffering = ref.watch(
      playerControllerProvider.select((s) => s.isBuffering),
    );
    final shuffleEnabled = ref.watch(
      playerControllerProvider.select((s) => s.shuffleEnabled),
    );
    final repeatMode = ref.watch(
      playerControllerProvider.select((s) => s.repeatMode),
    );
    final volume = ref.watch(
      playerControllerProvider.select((s) => s.volume),
    );
    final errorMessage = ref.watch(
      playerControllerProvider.select((s) => s.errorMessage),
    );
    final isQueueOpen = ref.watch(
      navigationProvider.select((s) => s.isQueuePanelOpen),
    );

    final isStarred = currentTrack == null
        ? false
        : ref.watch(
            starredOverridesProvider.select(
              (m) => m[currentTrack.id] ?? currentTrack.isStarred,
            ),
          );

    final controller = ref.read(playerControllerProvider.notifier);

    return Container(
      height: 90,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: MelodromeColors.playerBar,
        border: Border(top: BorderSide(color: MelodromeColors.border)),
      ),
      child: Row(
        children: [
          // Columna izquierda: Carátula + Metadatos + Favorito
          Expanded(
            flex: 3,
            child: currentTrack == null
                ? const Row(
                    children: [
                      CoverArtImage(coverArtId: null, size: 54),
                      SizedBox(width: 12),
                      Text(
                        'Listo para reproducir',
                        style: TextStyle(
                          color: MelodromeColors.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      GestureDetector(
                        onTap: currentTrack.albumId != null
                            ? () => ref
                                  .read(navigationProvider.notifier)
                                  .openAlbum(
                                    currentTrack.albumId!,
                                    title: currentTrack.album,
                                    coverArtId: currentTrack.coverArtId,
                                  )
                            : null,
                        child: CoverArtImage(
                          coverArtId: currentTrack.coverArtId,
                          size: 56,
                          borderRadius: 6,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: currentTrack.albumId != null
                                  ? () => ref
                                        .read(navigationProvider.notifier)
                                        .openAlbum(
                                          currentTrack.albumId!,
                                          title: currentTrack.album,
                                          coverArtId: currentTrack.coverArtId,
                                        )
                                  : null,
                              child: Text(
                                currentTrack.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            GestureDetector(
                              onTap: currentTrack.artistId != null
                                  ? () => ref
                                        .read(navigationProvider.notifier)
                                        .openArtist(
                                          currentTrack.artistId!,
                                          name: currentTrack.artist,
                                        )
                                  : null,
                              child: Text(
                                currentTrack.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: MelodromeColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: isStarred
                            ? 'Quitar de favoritos'
                            : 'Añadir a favoritos',
                        icon: Icon(
                          isStarred
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isStarred
                              ? MelodromeColors.accent
                              : MelodromeColors.textSecondary,
                          size: 20,
                        ),
                        onPressed: () async {
                          try {
                            await ref
                                .read(starredOverridesProvider.notifier)
                                .toggleTrack(currentTrack);
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No se pudo actualizar favorito.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
          ),

          // Columna central: Controles + Barra de progreso interactiva
          Expanded(
            flex: 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Aleatorio',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        size: 19,
                        color: shuffleEnabled
                            ? MelodromeColors.accent
                            : MelodromeColors.textSecondary,
                      ),
                      onPressed: controller.toggleShuffle,
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Anterior',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.skip_previous_rounded, size: 26),
                      onPressed:
                          currentTrack == null ? null : controller.skipPrevious,
                    ),
                    const SizedBox(width: 8),
                    _PlayPauseCircleButton(
                      enabled: currentTrack != null,
                      isPlaying: isPlaying,
                      isBuffering: isBuffering,
                      size: 38,
                      onTap: controller.togglePlayPause,
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Siguiente',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.skip_next_rounded, size: 26),
                      onPressed:
                          currentTrack == null ? null : controller.skipNext,
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Repetir (${repeatMode.name})',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        repeatMode == RepeatMode.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        size: 19,
                        color: repeatMode != RepeatMode.off
                            ? MelodromeColors.accent
                            : MelodromeColors.textSecondary,
                      ),
                      onPressed: controller.cycleRepeatMode,
                    ),
                  ],
                ),
                const InteractiveSeekBar(compact: true),
              ],
            ),
          ),

          // Columna derecha: Estado de red + Cola + Volumen
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (errorMessage != null)
                  IconButton(
                    tooltip: '$errorMessage (Pulsa para reintentar)',
                    icon: const Icon(
                      Icons.sync_problem_rounded,
                      color: Colors.orangeAccent,
                      size: 20,
                    ),
                    onPressed: controller.retryCurrentTrack,
                  ),
                if (currentTrack != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: MelodromeColors.cardHover,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      currentTrack.audioBadge,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: MelodromeColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Cola de reproducción',
                  icon: Icon(
                    Icons.queue_music_rounded,
                    size: 21,
                    color: isQueueOpen
                        ? MelodromeColors.accent
                        : MelodromeColors.textSecondary,
                  ),
                  onPressed: () {
                    ref.read(navigationProvider.notifier).toggleQueuePanel();
                  },
                ),
                IconButton(
                  tooltip: volume > 0 ? 'Silenciar' : 'Restaurar volumen',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    volume == 0
                        ? Icons.volume_off_rounded
                        : (volume < 0.5
                              ? Icons.volume_down_rounded
                              : Icons.volume_up_rounded),
                    size: 20,
                    color: MelodromeColors.textSecondary,
                  ),
                  onPressed: () {
                    controller.setVolume(volume > 0 ? 0.0 : 1.0);
                  },
                ),
                SizedBox(
                  width: 100,
                  child: Slider(
                    value: volume,
                    min: 0.0,
                    max: 1.0,
                    onChanged: controller.setVolume,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mini-reproductor flotante para Android con soporte de gestos horizontales y apertura full-screen.
class MobileFloatingMiniPlayer extends ConsumerWidget {
  const MobileFloatingMiniPlayer({super.key});

  void _openFullScreenPlayer(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const FullScreenPlayerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(
      playerControllerProvider.select((s) => s.currentTrack),
    );
    if (track == null) return const SizedBox.shrink();

    final isPlaying = ref.watch(
      playerControllerProvider.select((s) => s.isPlaying),
    );
    final isBuffering = ref.watch(
      playerControllerProvider.select((s) => s.isBuffering),
    );
    final isStarred = ref.watch(
      starredOverridesProvider.select((m) => m[track.id] ?? track.isStarred),
    );
    final dominant =
        ref
            .watch(dominantCoverColorProvider(track.coverArtId))
            .asData
            ?.value ??
        MelodromeColors.elevated;

    final tintedBg =
        Color.lerp(MelodromeColors.elevated, dominant, 0.32) ??
        MelodromeColors.elevated;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: GestureDetector(
        onTap: () => _openFullScreenPlayer(context),
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -180) {
            _openFullScreenPlayer(context);
          }
        },
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250) {
            ref.read(playerControllerProvider.notifier).skipNext();
          } else if (v > 250) {
            ref.read(playerControllerProvider.notifier).skipPrevious();
          }
        },
        child: Material(
          color: tintedBg,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          elevation: 6,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 6, 7),
                child: Row(
                  children: [
                    CoverArtImage(
                      coverArtId: track.coverArtId,
                      size: 42,
                      borderRadius: 6,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        isStarred
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isStarred
                            ? MelodromeColors.accent
                            : Colors.white,
                        size: 21,
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(starredOverridesProvider.notifier)
                              .toggleTrack(track);
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'No se pudo actualizar favorito.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: isBuffering
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 28,
                            ),
                      onPressed: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .togglePlayPause();
                      },
                    ),
                  ],
                ),
              ),
              const MiniProgressLine(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pantalla completa expandible de reproducción con gestos y carátula `size=600`.
class FullScreenPlayerSheet extends ConsumerWidget {
  const FullScreenPlayerSheet({super.key});

  void _openMobileQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: MelodromeColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.78,
        child: QueueView(onClose: () => Navigator.of(ctx).pop()),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(
      playerControllerProvider.select((s) => s.currentTrack),
    );
    if (track == null) {
      return const SizedBox.shrink();
    }

    final isPlaying = ref.watch(
      playerControllerProvider.select((s) => s.isPlaying),
    );
    final isBuffering = ref.watch(
      playerControllerProvider.select((s) => s.isBuffering),
    );
    final shuffleEnabled = ref.watch(
      playerControllerProvider.select((s) => s.shuffleEnabled),
    );
    final repeatMode = ref.watch(
      playerControllerProvider.select((s) => s.repeatMode),
    );
    final errorMessage = ref.watch(
      playerControllerProvider.select((s) => s.errorMessage),
    );
    final activeQuality = ref.watch(
      streamingQualityProvider.select((c) => c.activeQuality),
    );
    final isStarred = ref.watch(
      starredOverridesProvider.select((m) => m[track.id] ?? track.isStarred),
    );
    final dominant =
        ref
            .watch(dominantCoverColorProvider(track.coverArtId))
            .asData
            ?.value ??
        MelodromeColors.elevated;

    final controller = ref.read(playerControllerProvider.notifier);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(dominant, Colors.black, 0.22) ?? dominant,
            MelodromeColors.shellBackground,
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
          child: Column(
            children: [
              // Barra superior con gesto de cierre
              Row(
                children: [
                  IconButton(
                    tooltip: 'Minimizar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 32,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        const Text(
                          'REPRODUCIENDO DESDE ÁLBUM',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cola de reproducción',
                    onPressed: () => _openMobileQueue(context),
                    icon: const Icon(Icons.queue_music_rounded),
                  ),
                ],
              ),
              const Spacer(),

              // Carátula grande (600px) con swipe horizontal para cambiar canción
              LayoutBuilder(
                builder: (context, constraints) {
                  final artSize = (constraints.maxWidth - 12).clamp(
                    180.0,
                    360.0,
                  );
                  return GestureDetector(
                    onHorizontalDragEnd: (details) {
                      final v = details.primaryVelocity ?? 0;
                      if (v < -250) {
                        controller.skipNext();
                      } else if (v > 250) {
                        controller.skipPrevious();
                      }
                    },
                    child: CoverArtImage(
                      coverArtId: track.coverArtId,
                      size: artSize,
                      borderRadius: 14,
                      highResolution: true,
                    ),
                  );
                },
              ),
              const Spacer(),

              // Título, artista y botón de favorito
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isStarred
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 28,
                      color: isStarred ? MelodromeColors.accent : Colors.white,
                    ),
                    onPressed: () {
                      ref
                          .read(starredOverridesProvider.notifier)
                          .toggleTrack(track);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Barra de progreso interactiva
              if (errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.orangeAccent.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.sync_problem_rounded,
                        color: Colors.orangeAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorMessage,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: controller.retryCurrentTrack,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const InteractiveSeekBar(),
              const SizedBox(height: 10),

              // Controles principales
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.shuffle_rounded,
                      size: 24,
                      color: shuffleEnabled
                          ? MelodromeColors.accent
                          : Colors.white70,
                    ),
                    onPressed: controller.toggleShuffle,
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_previous_rounded, size: 38),
                    onPressed: controller.skipPrevious,
                  ),
                  _PlayPauseCircleButton(
                    enabled: true,
                    isPlaying: isPlaying,
                    isBuffering: isBuffering,
                    size: 64,
                    onTap: controller.togglePlayPause,
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_next_rounded, size: 38),
                    onPressed: controller.skipNext,
                  ),
                  IconButton(
                    icon: Icon(
                      repeatMode == RepeatMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      size: 24,
                      color: repeatMode != RepeatMode.off
                          ? MelodromeColors.accent
                          : Colors.white70,
                    ),
                    onPressed: controller.cycleRepeatMode,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Pie con badge de códec / transcoding y acceso a la cola
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        activeQuality.isOriginal
                            ? track.audioBadge
                            : '${activeQuality.format.toUpperCase()} · ${activeQuality.maxBitRate} kbps',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: MelodromeColors.accentBright,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _openMobileQueue(context),
                    icon: const Icon(Icons.playlist_play_rounded, size: 20),
                    label: const Text('Ver cola'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPauseCircleButton extends StatelessWidget {
  const _PlayPauseCircleButton({
    required this.enabled,
    required this.isPlaying,
    required this.isBuffering,
    required this.size,
    required this.onTap,
  });

  final bool enabled;
  final bool isPlaying;
  final bool isBuffering;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? Colors.white : Colors.white30,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: isBuffering
                ? SizedBox(
                    width: size * 0.45,
                    height: size * 0.45,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.black,
                    ),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.black,
                    size: size * 0.62,
                  ),
          ),
        ),
      ),
    );
  }
}
