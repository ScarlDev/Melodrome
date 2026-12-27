import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../providers/catalog_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/melodrome_theme.dart';
import '../widgets/album_card.dart';
import '../widgets/cover_art_image.dart';
import '../widgets/track_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchQueryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: TextField(
                    controller: _controller,
                    onChanged: (value) {
                      ref.read(searchQueryProvider.notifier).setQuery(value);
                    },
                    decoration: InputDecoration(
                      hintText: '¿Qué quieres escuchar hoy?',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Limpiar búsqueda',
                              icon: const Icon(Icons.close_rounded, size: 19),
                              onPressed: () {
                                _controller.clear();
                                ref.read(searchQueryProvider.notifier).clear();
                              },
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: query.trim().isEmpty
              ? const _EmptySearchPrompt()
              : resultsAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: MelodromeColors.accent,
                    ),
                  ),
                  error: (error, _) => Center(
                    child: Text(
                      '$error',
                      style: const TextStyle(
                        color: MelodromeColors.textSecondary,
                      ),
                    ),
                  ),
                  data: (results) {
                    if (results.isEmpty) {
                      return Center(
                        child: Text(
                          'Sin resultados para "$query"',
                          style: const TextStyle(
                            color: MelodromeColors.textSecondary,
                            fontSize: 15,
                          ),
                        ),
                      );
                    }

                    return CustomScrollView(
                      slivers: [
                        if (results.artists.isNotEmpty) ...[
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(20, 8, 20, 10),
                            sliver: SliverToBoxAdapter(
                              child: Text(
                                'Artistas',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 152,
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: results.artists.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(width: 14),
                                itemBuilder: (context, index) {
                                  final artist = results.artists[index];
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () {
                                      ref
                                          .read(navigationProvider.notifier)
                                          .openArtist(
                                            artist.id,
                                            name: artist.name,
                                            coverArtId: artist.coverArtId,
                                          );
                                    },
                                    child: Container(
                                      width: 124,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: MelodromeColors.card,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        children: [
                                          CoverArtImage(
                                            coverArtId: artist.coverArtId,
                                            size: 84,
                                            borderRadius: 42,
                                            fallbackIcon: Icons.person_rounded,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            artist.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                        if (results.albums.isNotEmpty) ...[
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(20, 22, 20, 10),
                            sliver: SliverToBoxAdapter(
                              child: Text(
                                'Álbumes',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 228,
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: results.albums.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(width: 14),
                                itemBuilder: (context, index) {
                                  final album = results.albums[index];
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
                          ),
                        ],
                        if (results.tracks.isNotEmpty) ...[
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(20, 22, 20, 8),
                            sliver: SliverToBoxAdapter(
                              child: Text(
                                'Canciones',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            sliver: SliverList.builder(
                              itemCount: results.tracks.length,
                              itemBuilder: (context, index) {
                                final track = results.tracks[index];
                                return TrackTile(
                                  track: track,
                                  showAlbumColumn: isWide,
                                  onPlay: () {
                                    ref
                                        .read(playerControllerProvider.notifier)
                                        .playTracks(
                                          results.tracks,
                                          initialIndex: index,
                                        );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                        const SliverToBoxAdapter(child: SizedBox(height: 120)),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EmptySearchPrompt extends StatelessWidget {
  const _EmptySearchPrompt();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.travel_explore_rounded,
            size: 54,
            color: MelodromeColors.textMuted,
          ),
          SizedBox(height: 12),
          Text(
            'Busca artistas, álbumes o pistas en tu Navidrome',
            style: TextStyle(
              color: MelodromeColors.textSecondary,
              fontSize: 14.5,
            ),
          ),
        ],
      ),
    );
  }
}
