import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../../core/errors/subsonic_exception.dart';
import '../../data/models/track.dart';
import '../providers/catalog_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/melodrome_theme.dart';
import '../widgets/album_card.dart';
import '../widgets/cover_art_image.dart';
import '../widgets/track_tile.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({
    super.key,
    this.playlistsOnly = false,
  });

  final bool playlistsOnly;

  static const List<String> _tabs = [
    'Álbumes',
    'Canciones',
    'Artistas',
    'Favoritos',
    'Playlists',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedTab = playlistsOnly
        ? 4
        : ref.watch(navigationProvider.select((s) => s.libraryTabIndex));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  playlistsOnly ? 'Tus Playlists' : 'Tu Biblioteca',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Recargar biblioteca',
                onPressed: () {
                  ref.invalidate(libraryAlbumsProvider);
                  ref.invalidate(librarySongsProvider);
                  ref.invalidate(libraryArtistsProvider);
                  ref.invalidate(favoritesProvider);
                  ref.invalidate(playlistsProvider);
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        if (!playlistsOnly)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++) ...[
                  ChoiceChip(
                    label: Text(_tabs[i]),
                    selected: selectedTab == i,
                    selectedColor: MelodromeColors.accent,
                    backgroundColor: MelodromeColors.cardHover,
                    labelStyle: TextStyle(
                      color: selectedTab == i
                          ? Colors.black
                          : MelodromeColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    showCheckmark: false,
                    onSelected: (_) {
                      ref.read(navigationProvider.notifier).setLibraryTab(i);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        Expanded(
          child: switch (selectedTab) {
            0 => const _AlbumsGridTab(),
            1 => const _AllSongsTab(),
            2 => const _ArtistsListTab(),
            3 => const _FavoritesTab(),
            _ => const _PlaylistsListTab(),
          },
        ),
      ],
    );
  }
}

enum _SongsSortMode {
  title('Título (A-Z)'),
  artist('Artista'),
  album('Álbum'),
  year('Año (más recientes)');

  const _SongsSortMode(this.label);
  final String label;
}

class _AllSongsTab extends ConsumerStatefulWidget {
  const _AllSongsTab();

  @override
  ConsumerState<_AllSongsTab> createState() => _AllSongsTabState();
}

class _AllSongsTabState extends ConsumerState<_AllSongsTab> {
  final _filterController = TextEditingController();
  String _filterQuery = '';
  _SongsSortMode _sortMode = _SongsSortMode.title;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  List<Track> _applyFilterAndSort(List<Track> source) {
    final q = _filterQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? [...source]
        : source.where((t) {
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q);
          }).toList();

    switch (_sortMode) {
      case _SongsSortMode.title:
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case _SongsSortMode.artist:
        filtered.sort((a, b) {
          final c = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
          return c != 0
              ? c
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      case _SongsSortMode.album:
        filtered.sort((a, b) {
          final c = a.album.toLowerCase().compareTo(b.album.toLowerCase());
          if (c != 0) return c;
          return (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
        });
      case _SongsSortMode.year:
        filtered.sort((a, b) {
          final c = (b.year ?? 0).compareTo(a.year ?? 0);
          return c != 0
              ? c
              : a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final songsAsync = ref.watch(librarySongsProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return songsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            err is SubsonicException ? err.message : '$err',
            textAlign: TextAlign.center,
            style: const TextStyle(color: MelodromeColors.textSecondary),
          ),
        ),
      ),
      data: (allSongs) {
        if (allSongs.isEmpty) {
          return const Center(
            child: Text(
              'No se encontraron canciones en tu servidor.',
              style: TextStyle(color: MelodromeColors.textSecondary),
            ),
          );
        }

        final visibleSongs = _applyFilterAndSort(allSongs);

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MelodromeColors.accent,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: visibleSongs.isEmpty
                          ? null
                          : () {
                              ref
                                  .read(playerControllerProvider.notifier)
                                  .playTracks(visibleSongs, shuffle: false);
                            },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        'Reproducir (${visibleSongs.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: visibleSongs.isEmpty
                          ? null
                          : () {
                              ref
                                  .read(playerControllerProvider.notifier)
                                  .playTracks(visibleSongs, shuffle: true);
                            },
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Aleatorio'),
                    ),
                    PopupMenuButton<_SongsSortMode>(
                      tooltip: 'Ordenar canciones',
                      color: MelodromeColors.elevated,
                      initialValue: _sortMode,
                      onSelected: (mode) => setState(() => _sortMode = mode),
                      itemBuilder: (context) => [
                        for (final mode in _SongsSortMode.values)
                          PopupMenuItem(
                            value: mode,
                            child: Text(mode.label),
                          ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: MelodromeColors.cardHover,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: MelodromeColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sort_rounded, size: 17),
                            const SizedBox(width: 6),
                            Text(
                              _sortMode.label,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 280 : double.infinity,
                      ),
                      child: TextField(
                        controller: _filterController,
                        onChanged: (value) =>
                            setState(() => _filterQuery = value),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Filtrar canciones...',
                          prefixIcon: const Icon(Icons.filter_list_rounded, size: 19),
                          suffixIcon: _filterQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  onPressed: () {
                                    _filterController.clear();
                                    setState(() => _filterQuery = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (visibleSongs.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'Ninguna canción coincide con "$_filterQuery"',
                      style: const TextStyle(
                        color: MelodromeColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverList.builder(
                  itemCount: visibleSongs.length,
                  itemBuilder: (context, index) {
                    final track = visibleSongs[index];
                    return TrackTile(
                      track: track,
                      indexNumber: index + 1,
                      showCoverArt: true,
                      showAlbumColumn: isWide,
                      onPlay: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playTracks(visibleSongs, initialIndex: index);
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

class _AlbumsGridTab extends ConsumerWidget {
  const _AlbumsGridTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumsAsync = ref.watch(libraryAlbumsProvider);

    return albumsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => Center(child: Text('$err')),
      data: (albums) {
        if (albums.isEmpty) {
          return const Center(
            child: Text(
              'No hay álbumes en el servidor.',
              style: TextStyle(color: MelodromeColors.textSecondary),
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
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
        );
      },
    );
  }
}

class _ArtistsListTab extends ConsumerWidget {
  const _ArtistsListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artistsAsync = ref.watch(libraryArtistsProvider);

    return artistsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => Center(child: Text('$err')),
      data: (artists) {
        if (artists.isEmpty) {
          return const Center(
            child: Text(
              'No se encontraron artistas.',
              style: TextStyle(color: MelodromeColors.textSecondary),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 120),
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: CoverArtImage(
                coverArtId: artist.coverArtId,
                size: 48,
                borderRadius: 24,
                fallbackIcon: Icons.person_rounded,
              ),
              title: Text(
                artist.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${artist.albumCount} ${artist.albumCount == 1 ? "álbum" : "álbumes"}',
                style: const TextStyle(color: MelodromeColors.textSecondary),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: MelodromeColors.textMuted,
              ),
              onTap: () {
                ref
                    .read(navigationProvider.notifier)
                    .openArtist(
                      artist.id,
                      name: artist.name,
                      coverArtId: artist.coverArtId,
                    );
              },
            );
          },
        );
      },
    );
  }
}

class _FavoritesTab extends ConsumerWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favAsync = ref.watch(favoritesProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return favAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => Center(child: Text('$err')),
      data: (favs) {
        if (favs.tracks.isEmpty && favs.albums.isEmpty) {
          return const Center(
            child: Text(
              'Aún no has marcado canciones o álbumes favoritos.',
              style: TextStyle(color: MelodromeColors.textSecondary),
            ),
          );
        }

        return CustomScrollView(
          slivers: [
            if (favs.albums.isNotEmpty) ...[
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Álbumes favoritos',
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
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: favs.albums.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final album = favs.albums[index];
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
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
            if (favs.tracks.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: MelodromeColors.accent,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () {
                          ref
                              .read(playerControllerProvider.notifier)
                              .playTracks(favs.tracks, shuffle: false);
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          'Reproducir (${favs.tracks.length})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          ref
                              .read(playerControllerProvider.notifier)
                              .playTracks(favs.tracks, shuffle: true);
                        },
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: const Text('Aleatorio'),
                      ),
                    ],
                  ),
                ),
              ),
            if (favs.tracks.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverList.builder(
                  itemCount: favs.tracks.length,
                  itemBuilder: (context, index) {
                    final track = favs.tracks[index];
                    return TrackTile(
                      track: track,
                      indexNumber: index + 1,
                      showAlbumColumn: isWide,
                      onPlay: () {
                        ref
                            .read(playerControllerProvider.notifier)
                            .playTracks(favs.tracks, initialIndex: index);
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

class _PlaylistsListTab extends ConsumerWidget {
  const _PlaylistsListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);

    return playlistsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: MelodromeColors.accent),
      ),
      error: (err, _) => Center(child: Text('$err')),
      data: (playlists) {
        if (playlists.isEmpty) {
          return const Center(
            child: Text(
              'No tienes playlists creadas en Navidrome.',
              style: TextStyle(color: MelodromeColors.textSecondary),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 120),
          itemCount: playlists.length,
          itemBuilder: (context, index) {
            final pl = playlists[index];
            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: CoverArtImage(
                coverArtId: pl.coverArtId,
                size: 50,
                borderRadius: 6,
                fallbackIcon: Icons.queue_music_rounded,
              ),
              title: Text(
                pl.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${pl.songCount} pistas · ${MelodromeTheme.formatDuration(pl.duration)}',
                style: const TextStyle(color: MelodromeColors.textSecondary),
              ),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                color: MelodromeColors.textMuted,
              ),
              onTap: () {
                ref
                    .read(navigationProvider.notifier)
                    .openPlaylist(
                      pl.id,
                      name: pl.name,
                      coverArtId: pl.coverArtId,
                    );
              },
            );
          },
        );
      },
    );
  }
}
