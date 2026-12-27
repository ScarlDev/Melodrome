import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../../data/models/track.dart';
import '../providers/catalog_providers.dart';
import '../providers/core_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/dominant_color_provider.dart';
import '../theme/melodrome_theme.dart';
import '../widgets/album_card.dart';
import '../widgets/cover_art_image.dart';
import '../widgets/track_tile.dart';

/// Renderiza la vista de detalle activa (Álbum, Artista o Playlist) con degradado dinámico.
class DetailRouteScreen extends ConsumerWidget {
  const DetailRouteScreen({
    super.key,
    required this.route,
  });

  final DetailRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (route.kind) {
      DetailKind.album => _AlbumDetailScreen(route: route),
      DetailKind.artist => _ArtistDetailScreen(route: route),
      DetailKind.playlist => _PlaylistDetailScreen(route: route),
    };
  }
}

class _AlbumDetailScreen extends ConsumerWidget {
  const _AlbumDetailScreen({required this.route});

  final DetailRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(albumDetailProvider(route.id));
    final coverId =
        detailAsync.asData?.value.summary.coverArtId ?? route.coverArtIdHint;
    final dominantColor =
        ref.watch(dominantCoverColorProvider(coverId)).asData?.value ??
        MelodromeColors.elevated;
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return detailAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => _DetailErrorView(message: '$err'),
      data: (albumDetail) {
        final summary = albumDetail.summary;
        final tracks = [...albumDetail.tracks]
          ..sort((a, b) {
            final discCmp = (a.discNumber ?? 1).compareTo(b.discNumber ?? 1);
            if (discCmp != 0) return discCmp;
            return (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
          });

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _DynamicHeaderBanner(
                dominantColor: dominantColor,
                coverArtId: summary.coverArtId,
                badgeLabel: 'ÁLBUM',
                title: summary.name,
                subtitle: [
                  summary.artist,
                  if (summary.year != null) '${summary.year}',
                  '${tracks.length} canciones',
                  MelodromeTheme.formatDuration(summary.duration),
                ].join(' · '),
                onSubtitleTap: summary.artistId != null
                    ? () => ref
                          .read(navigationProvider.notifier)
                          .openArtist(summary.artistId!, name: summary.artist)
                    : null,
                tracksToPlay: tracks,
                albumIdForFavorite: summary.id,
                initialAlbumStarred: summary.isStarred,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverList.builder(
                itemCount: tracks.length,
                itemBuilder: (context, index) {
                  final track = tracks[index];
                  return TrackTile(
                    track: track,
                    indexNumber: track.trackNumber ?? (index + 1),
                    showCoverArt: false,
                    showAlbumColumn: isWide,
                    onPlay: () {
                      ref
                          .read(playerControllerProvider.notifier)
                          .playTracks(tracks, initialIndex: index);
                    },
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        );
      },
    );
  }
}

class _PlaylistDetailScreen extends ConsumerWidget {
  const _PlaylistDetailScreen({required this.route});

  final DetailRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(playlistDetailProvider(route.id));
    final coverId =
        detailAsync.asData?.value.summary.coverArtId ?? route.coverArtIdHint;
    final dominantColor =
        ref.watch(dominantCoverColorProvider(coverId)).asData?.value ??
        MelodromeColors.elevated;
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return detailAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => _DetailErrorView(message: '$err'),
      data: (playlistDetail) {
        final summary = playlistDetail.summary;
        final tracks = playlistDetail.tracks;

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _DynamicHeaderBanner(
                dominantColor: dominantColor,
                coverArtId: summary.coverArtId,
                badgeLabel: 'PLAYLIST',
                title: summary.name,
                subtitle: [
                  if (summary.owner != null) summary.owner!,
                  '${tracks.length} pistas',
                  MelodromeTheme.formatDuration(summary.duration),
                ].join(' · '),
                tracksToPlay: tracks,
                fallbackIcon: Icons.queue_music_rounded,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverList.builder(
                itemCount: tracks.length,
                itemBuilder: (context, index) {
                  final track = tracks[index];
                  return TrackTile(
                    track: track,
                    indexNumber: index + 1,
                    showCoverArt: true,
                    showAlbumColumn: isWide,
                    onPlay: () {
                      ref
                          .read(playerControllerProvider.notifier)
                          .playTracks(tracks, initialIndex: index);
                    },
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        );
      },
    );
  }
}

class _ArtistDetailScreen extends ConsumerWidget {
  const _ArtistDetailScreen({required this.route});

  final DetailRoute route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(artistDetailProvider(route.id));
    final coverId =
        detailAsync.asData?.value.summary.coverArtId ?? route.coverArtIdHint;
    final dominantColor =
        ref.watch(dominantCoverColorProvider(coverId)).asData?.value ??
        MelodromeColors.elevated;

    return detailAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => _DetailErrorView(message: '$err'),
      data: (artistDetail) {
        final artist = artistDetail.summary;
        final albums = artistDetail.albums;

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _DynamicHeaderBanner(
                dominantColor: dominantColor,
                coverArtId: artist.coverArtId,
                badgeLabel: 'ARTISTA',
                title: artist.name,
                subtitle:
                    '${albums.length} ${albums.length == 1 ? "álbum" : "álbumes"} en tu biblioteca',
                circularCover: true,
                fallbackIcon: Icons.person_rounded,
                onPlayArtistRadio: albums.isNotEmpty
                    ? () async {
                        final started = await ref
                            .read(playerControllerProvider.notifier)
                            .playAlbumById(albums.first.id);
                        if (!started && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No se pudo iniciar la reproducción del artista.',
                              ),
                            ),
                          );
                        }
                      }
                    : null,
              ),
            ),
            if (artistDetail.biography != null &&
                artistDetail.biography!.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    artistDetail.biography!.replaceAll(RegExp(r'<[^>]*>'), ''),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: MelodromeColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Discografía',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  mainAxisExtent: 234,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                ),
                itemCount: albums.length,
                itemBuilder: (context, index) {
                  final album = albums[index];
                  return AlbumCard(
                    album: album,
                    onTap: () {
                      ref
                          .read(navigationProvider.notifier)
                          .openAlbum(
                            album.id,
                            title: album.name,
                            coverArtId: album.coverArtId,
                          );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DynamicHeaderBanner extends ConsumerStatefulWidget {
  const _DynamicHeaderBanner({
    required this.dominantColor,
    required this.coverArtId,
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    this.tracksToPlay = const [],
    this.onPlayArtistRadio,
    this.onSubtitleTap,
    this.circularCover = false,
    this.fallbackIcon = Icons.album_rounded,
    this.albumIdForFavorite,
    this.initialAlbumStarred = false,
  });

  final Color dominantColor;
  final String? coverArtId;
  final String badgeLabel;
  final String title;
  final String subtitle;
  final List<Track> tracksToPlay;
  final Future<void> Function()? onPlayArtistRadio;
  final VoidCallback? onSubtitleTap;
  final bool circularCover;
  final IconData fallbackIcon;
  final String? albumIdForFavorite;
  final bool initialAlbumStarred;

  @override
  ConsumerState<_DynamicHeaderBanner> createState() =>
      _DynamicHeaderBannerState();
}

class _DynamicHeaderBannerState extends ConsumerState<_DynamicHeaderBanner> {
  late bool _isAlbumStarred;
  bool _loadingAction = false;

  @override
  void initState() {
    super.initState();
    _isAlbumStarred = widget.initialAlbumStarred;
  }

  Future<void> _toggleAlbumFavorite() async {
    final albumId = widget.albumIdForFavorite;
    if (albumId == null) return;
    final next = !_isAlbumStarred;
    setState(() => _isAlbumStarred = next);
    try {
      await ref
          .read(musicRepositoryProvider)
          .setAlbumStarred(albumId, starred: next);
      ref.invalidate(favoritesProvider);
    } catch (_) {
      if (mounted) {
        setState(() => _isAlbumStarred = !next);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar favorito del álbum.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;
    final coverSize = isWide ? 184.0 : 148.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            widget.dominantColor.withValues(alpha: 0.78),
            MelodromeColors.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: 'Volver',
            style: IconButton.styleFrom(
              backgroundColor: Colors.black38,
            ),
            onPressed: () => ref.read(navigationProvider.notifier).popDetail(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const SizedBox(height: 14),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CoverArtImage(
                  coverArtId: widget.coverArtId,
                  size: coverSize,
                  borderRadius: widget.circularCover ? coverSize / 2 : 10,
                  highResolution: true,
                  fallbackIcon: widget.fallbackIcon,
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _HeaderTitles(
                    badgeLabel: widget.badgeLabel,
                    title: widget.title,
                    subtitle: widget.subtitle,
                    onSubtitleTap: widget.onSubtitleTap,
                    isWide: true,
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: CoverArtImage(
                    coverArtId: widget.coverArtId,
                    size: coverSize,
                    borderRadius: widget.circularCover ? coverSize / 2 : 10,
                    highResolution: true,
                    fallbackIcon: widget.fallbackIcon,
                  ),
                ),
                const SizedBox(height: 16),
                _HeaderTitles(
                  badgeLabel: widget.badgeLabel,
                  title: widget.title,
                  subtitle: widget.subtitle,
                  onSubtitleTap: widget.onSubtitleTap,
                  isWide: false,
                ),
              ],
            ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.tracksToPlay.isNotEmpty ||
                  widget.onPlayArtistRadio != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: MelodromeColors.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 13,
                    ),
                  ),
                  onPressed: _loadingAction
                      ? null
                      : () async {
                          if (widget.tracksToPlay.isNotEmpty) {
                            await ref
                                .read(playerControllerProvider.notifier)
                                .playTracks(
                                  widget.tracksToPlay,
                                  shuffle: false,
                                );
                          } else if (widget.onPlayArtistRadio != null) {
                            setState(() => _loadingAction = true);
                            try {
                              await widget.onPlayArtistRadio!();
                            } finally {
                              if (mounted) {
                                setState(() => _loadingAction = false);
                              }
                            }
                          }
                        },
                  icon: _loadingAction
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.black,
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 24),
                  label: const Text(
                    'Reproducir',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              if (widget.tracksToPlay.length > 1)
                OutlinedButton.icon(
                  onPressed: () {
                    ref
                        .read(playerControllerProvider.notifier)
                        .playTracks(widget.tracksToPlay, shuffle: true);
                  },
                  icon: const Icon(Icons.shuffle_rounded, size: 19),
                  label: const Text('Aleatorio'),
                ),
              if (widget.albumIdForFavorite != null)
                IconButton(
                  tooltip: _isAlbumStarred
                      ? 'Quitar álbum de favoritos'
                      : 'Añadir álbum a favoritos',
                  icon: Icon(
                    _isAlbumStarred
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: _isAlbumStarred
                        ? MelodromeColors.accent
                        : MelodromeColors.textSecondary,
                    size: 26,
                  ),
                  onPressed: _toggleAlbumFavorite,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderTitles extends StatelessWidget {
  const _HeaderTitles({
    required this.badgeLabel,
    required this.title,
    required this.subtitle,
    required this.isWide,
    this.onSubtitleTap,
  });

  final String badgeLabel;
  final String title;
  final String subtitle;
  final bool isWide;
  final VoidCallback? onSubtitleTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          badgeLabel,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: isWide ? 34 : 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onSubtitleTap,
          child: Text(
            subtitle,
            style: TextStyle(
              color: onSubtitleTap != null
                  ? Colors.white
                  : MelodromeColors.textSecondary,
              fontWeight:
                  onSubtitleTap != null ? FontWeight.w600 : FontWeight.w400,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailErrorView extends ConsumerWidget {
  const _DetailErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: MelodromeColors.textSecondary),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => ref.read(navigationProvider.notifier).popDetail(),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}
