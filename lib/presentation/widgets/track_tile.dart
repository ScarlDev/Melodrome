import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../../data/models/track.dart';
import '../providers/catalog_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/melodrome_theme.dart';
import 'cover_art_image.dart';

/// Fila de canción optimizada para listas virtualizadas (`SliverList` / `ListView.builder`).
/// Usa selectores granulares de Riverpod para que solo se reconstruya si cambia su estado activo.
class TrackTile extends ConsumerWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onPlay,
    this.indexNumber,
    this.showCoverArt = true,
    this.showAlbumColumn = false,
  });

  final Track track;
  final VoidCallback onPlay;
  final int? indexNumber;
  final bool showCoverArt;
  final bool showAlbumColumn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrentTrack = ref.watch(
      playerControllerProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = ref.watch(
      playerControllerProvider.select(
        (s) => s.currentTrack?.id == track.id && s.isPlaying,
      ),
    );
    final isStarred = ref.watch(
      starredOverridesProvider.select(
        (overrides) => overrides[track.id] ?? track.isStarred,
      ),
    );

    final titleColor = isCurrentTrack
        ? MelodromeColors.accent
        : MelodromeColors.textPrimary;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onPlay,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            if (indexNumber != null)
              SizedBox(
                width: 32,
                child: Center(
                  child: isCurrentTrack
                      ? Icon(
                          isPlaying
                              ? Icons.graphic_eq_rounded
                              : Icons.pause_rounded,
                          size: 18,
                          color: MelodromeColors.accent,
                        )
                      : Text(
                          '$indexNumber',
                          style: const TextStyle(
                            color: MelodromeColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                ),
              ),
            if (showCoverArt) ...[
              CoverArtImage(
                coverArtId: track.coverArtId,
                size: 44,
                borderRadius: 6,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontWeight:
                          isCurrentTrack ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (track.suffix != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: MelodromeColors.elevated,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            track.suffix!.toUpperCase(),
                            style: const TextStyle(
                              color: MelodromeColors.textSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          track.artist,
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
                ],
              ),
            ),
            if (showAlbumColumn) ...[
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: Text(
                  track.album,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MelodromeColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
            IconButton(
              tooltip: isStarred ? 'Quitar de favoritos' : 'Añadir a favoritos',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                isStarred
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 19,
                color: isStarred
                    ? MelodromeColors.accent
                    : MelodromeColors.textSecondary,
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
                        content: Text('No se pudo actualizar favorito.'),
                      ),
                    );
                  }
                }
              },
            ),
            SizedBox(
              width: 44,
              child: Text(
                MelodromeTheme.formatDuration(track.duration),
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: MelodromeColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
            ),
            PopupMenuButton<_TrackMenuAction>(
              tooltip: 'Más opciones',
              icon: const Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: MelodromeColors.textSecondary,
              ),
              color: MelodromeColors.elevated,
              onSelected: (action) {
                final player = ref.read(playerControllerProvider.notifier);
                final nav = ref.read(navigationProvider.notifier);
                switch (action) {
                  case _TrackMenuAction.playNext:
                    player.playNext(track);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Se reproducirá a continuación: ${track.title}',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  case _TrackMenuAction.addToQueue:
                    player.addToQueue(track);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Añadida a la cola: ${track.title}'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  case _TrackMenuAction.goToAlbum:
                    if (track.albumId != null) {
                      nav.openAlbum(
                        track.albumId!,
                        title: track.album,
                        coverArtId: track.coverArtId,
                      );
                    }
                  case _TrackMenuAction.goToArtist:
                    if (track.artistId != null) {
                      nav.openArtist(track.artistId!, name: track.artist);
                    }
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _TrackMenuAction.playNext,
                  child: Text('Reproducir a continuación'),
                ),
                const PopupMenuItem(
                  value: _TrackMenuAction.addToQueue,
                  child: Text('Añadir a la cola'),
                ),
                if (track.albumId != null)
                  const PopupMenuItem(
                    value: _TrackMenuAction.goToAlbum,
                    child: Text('Ir al álbum'),
                  ),
                if (track.artistId != null)
                  const PopupMenuItem(
                    value: _TrackMenuAction.goToArtist,
                    child: Text('Ir al artista'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _TrackMenuAction {
  playNext,
  addToQueue,
  goToAlbum,
  goToArtist,
}
