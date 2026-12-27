import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../theme/melodrome_theme.dart';
import 'cover_art_image.dart';

/// Panel / hoja modal de Cola de reproducción virtualizada y reordenable.
class QueueView extends ConsumerWidget {
  const QueueView({
    super.key,
    this.onClose,
  });

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(playerControllerProvider.select((s) => s.queue));
    final currentIndex = ref.watch(
      playerControllerProvider.select((s) => s.currentIndex),
    );

    return Material(
      color: MelodromeColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.queue_music_rounded,
                  color: MelodromeColors.accent,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cola (${queue.length})',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (queue.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      ref.read(playerControllerProvider.notifier).clearQueue();
                    },
                    child: const Text('Vaciar'),
                  ),
                if (onClose != null)
                  IconButton(
                    tooltip: 'Cerrar cola',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: queue.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'La cola está vacía.\nElige un álbum o canción para empezar.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: MelodromeColors.textSecondary),
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: queue.length,
                    onReorderItem: (oldIndex, newIndex) {
                      ref
                          .read(playerControllerProvider.notifier)
                          .reorderQueue(oldIndex, newIndex);
                    },
                    itemBuilder: (context, index) {
                      final track = queue[index];
                      final isActive = index == currentIndex;

                      return ListTile(
                        key: ValueKey('queue_${track.id}_$index'),
                        dense: true,
                        selected: isActive,
                        selectedTileColor: MelodromeColors.accent.withValues(
                          alpha: 0.10,
                        ),
                        leading: CoverArtImage(
                          coverArtId: track.coverArtId,
                          size: 40,
                          borderRadius: 5,
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive
                                ? MelodromeColors.accent
                                : MelodromeColors.textPrimary,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MelodromeColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        onTap: () {
                          ref
                              .read(playerControllerProvider.notifier)
                              .jumpToQueueIndex(index);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Quitar de la cola',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: MelodromeColors.textMuted,
                              ),
                              onPressed: () {
                                ref
                                    .read(playerControllerProvider.notifier)
                                    .removeFromQueue(index);
                              },
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  size: 19,
                                  color: MelodromeColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
