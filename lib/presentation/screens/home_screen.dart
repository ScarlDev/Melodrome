import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/subsonic_exception.dart';
import '../../data/models/album.dart';
import '../providers/catalog_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/melodrome_theme.dart';
import '../widgets/album_card.dart';
import '../widgets/cover_art_image.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Buenos días';
    if (hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(homeFeedProvider);

    return RefreshIndicator(
      color: MelodromeColors.accent,
      onRefresh: () => ref.refresh(homeFeedProvider.future),
      child: feedAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: MelodromeColors.accent),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 46,
                  color: MelodromeColors.textMuted,
                ),
                const SizedBox(height: 12),
                Text(
                  error is SubsonicException ? error.message : '$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: MelodromeColors.textSecondary),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(homeFeedProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
        data: (feed) {
          final quickPicks = <AlbumSummary>[
            ...feed.recentAlbums,
            ...feed.frequentAlbums,
          ];
          final seenIds = <String>{};
          final uniqueQuickPicks = <AlbumSummary>[];
          for (final album in quickPicks) {
            if (seenIds.add(album.id)) {
              uniqueQuickPicks.add(album);
              if (uniqueQuickPicks.length >= 6) break;
            }
          }

          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _greeting(),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualizar inicio',
                        onPressed: () => ref.invalidate(homeFeedProvider),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              if (uniqueQuickPicks.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 340,
                          mainAxisExtent: 58,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: uniqueQuickPicks.length,
                    itemBuilder: (context, index) {
                      final album = uniqueQuickPicks[index];
                      return _QuickPickTile(album: album);
                    },
                  ),
                ),
              if (feed.recentAlbums.isNotEmpty)
                _AlbumCarouselSliver(
                  title: 'Escuchados recientemente',
                  albums: feed.recentAlbums,
                ),
              if (feed.newestAlbums.isNotEmpty)
                _AlbumCarouselSliver(
                  title: 'Añadidos recientemente',
                  albums: feed.newestAlbums,
                ),
              if (feed.frequentAlbums.isNotEmpty)
                _AlbumCarouselSliver(
                  title: 'Tus más reproducidos',
                  albums: feed.frequentAlbums,
                ),
              if (feed.randomAlbums.isNotEmpty)
                _AlbumCarouselSliver(
                  title: 'Descubre en tu biblioteca',
                  albums: feed.randomAlbums,
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          );
        },
      ),
    );
  }
}

class _QuickPickTile extends ConsumerWidget {
  const _QuickPickTile({required this.album});

  final AlbumSummary album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: MelodromeColors.cardHover.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          ref
              .read(navigationProvider.notifier)
              .openAlbum(
                album.id,
                title: album.name,
                coverArtId: album.coverArtId,
              );
        },
        child: Row(
          children: [
            CoverArtImage(
              coverArtId: album.coverArtId,
              size: 58,
              borderRadius: 0,
              fallbackIcon: Icons.album_rounded,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                album.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }
}

class _AlbumCarouselSliver extends ConsumerWidget {
  const _AlbumCarouselSliver({
    required this.title,
    required this.albums,
  });

  final String title;
  final List<AlbumSummary> albums;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 228,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: albums.length,
                separatorBuilder: (context, index) => const SizedBox(width: 14),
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
        ),
      ),
    );
  }
}
