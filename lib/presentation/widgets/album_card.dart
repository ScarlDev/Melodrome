import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../../data/models/album.dart';
import '../theme/melodrome_theme.dart';
import 'cover_art_image.dart';

/// Tarjeta de álbum estilo Spotify con botón flotante verde al pasar el ratón.
class AlbumCard extends ConsumerStatefulWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
    this.width = 168,
  });

  final AlbumSummary album;
  final VoidCallback onTap;
  final double width;

  @override
  ConsumerState<AlbumCard> createState() => _AlbumCardState();
}

class _AlbumCardState extends ConsumerState<AlbumCard> {
  bool _hovered = false;
  bool _loadingPlay = false;

  Future<void> _quickPlayAlbum() async {
    if (_loadingPlay) return;
    setState(() => _loadingPlay = true);
    try {
      final started = await ref
          .read(playerControllerProvider.notifier)
          .playAlbumById(widget.album.id);
      if (!started && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo reproducir el álbum.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingPlay = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final coverSize = widget.width - 24;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: widget.width,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _hovered ? MelodromeColors.cardHover : MelodromeColors.card,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  CoverArtImage(
                    coverArtId: widget.album.coverArtId,
                    size: coverSize,
                    borderRadius: 8,
                    fallbackIcon: Icons.album_rounded,
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: IgnorePointer(
                      ignoring: !(_hovered || _loadingPlay),
                      child: AnimatedOpacity(
                        opacity: (_hovered || _loadingPlay) ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 150),
                        child: Material(
                          color: MelodromeColors.accent,
                          shape: const CircleBorder(),
                          elevation: 6,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _quickPlayAlbum,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: _loadingPlay
                                  ? const Padding(
                                      padding: EdgeInsets.all(11),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.black,
                                      size: 26,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                widget.album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: MelodromeColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.album.year != null
                    ? '${widget.album.year} · ${widget.album.artist}'
                    : widget.album.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: MelodromeColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
