import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/controller/player_controller.dart';
import '../../core/config/app_constants.dart';
import '../providers/catalog_providers.dart';
import '../providers/core_providers.dart';
import '../providers/navigation_provider.dart';
import '../theme/melodrome_theme.dart';
import '../widgets/player_bars.dart';
import '../widgets/queue_view.dart';
import 'detail_screens.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

/// Contenedor adaptativo principal (Fedora Linux Desktop vs Android Mobile).
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canPopDetail = ref.watch(
      navigationProvider.select((s) => s.canPopDetail),
    );
    final isDesktop =
        MediaQuery.sizeOf(context).width >= MelodromeTheme.desktopBreakpoint;

    return PopScope(
      canPop: !canPopDetail,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ref.read(navigationProvider.notifier).popDetail();
        }
      },
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.space): _TogglePlayIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _TogglePlayIntent: _TogglePlayAction(
              onToggle: () =>
                  ref.read(playerControllerProvider.notifier).togglePlayPause(),
            ),
          },
          child: isDesktop
              ? const _DesktopSpotifyLayout()
              : const _MobileSpotifyLayout(),
        ),
      ),
    );
  }
}

class _TogglePlayIntent extends Intent {
  const _TogglePlayIntent();
}

/// Solo intercepta la barra espaciadora cuando el foco NO está en un campo de texto,
/// evitando bloquear espacios al escribir en Buscar o Login.
class _TogglePlayAction extends Action<_TogglePlayIntent> {
  _TogglePlayAction({required this.onToggle});

  final VoidCallback onToggle;

  bool _isEditingText() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  bool isEnabled(_TogglePlayIntent intent) => !_isEditingText();

  @override
  bool consumesKey(_TogglePlayIntent intent) => !_isEditingText();

  @override
  Object? invoke(_TogglePlayIntent intent) {
    if (!_isEditingText()) {
      onToggle();
    }
    return null;
  }
}

class _ActiveMainContent extends ConsumerWidget {
  const _ActiveMainContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeDetail = ref.watch(
      navigationProvider.select((s) => s.activeDetail),
    );
    final section = ref.watch(navigationProvider.select((s) => s.section));

    if (activeDetail != null) {
      return DetailRouteScreen(
        key: ValueKey('${activeDetail.kind.name}_${activeDetail.id}'),
        route: activeDetail,
      );
    }

    return switch (section) {
      PrimarySection.home => const HomeScreen(),
      PrimarySection.search => const SearchScreen(),
      PrimarySection.library => const LibraryScreen(),
      PrimarySection.playlists => const LibraryScreen(playlistsOnly: true),
      PrimarySection.settings => const SettingsScreen(),
    };
  }
}

class _DesktopSpotifyLayout extends ConsumerWidget {
  const _DesktopSpotifyLayout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isQueueOpen = ref.watch(
      navigationProvider.select((s) => s.isQueuePanelOpen),
    );

    return Scaffold(
      backgroundColor: MelodromeColors.shellBackground,
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
              child: Row(
                children: [
                  const _DesktopSidebar(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: const ColoredBox(
                        color: MelodromeColors.surface,
                        child: _ActiveMainContent(),
                      ),
                    ),
                  ),
                  if (isQueueOpen) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 320,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: QueueView(
                          onClose: () {
                            ref
                                .read(navigationProvider.notifier)
                                .setQueuePanelOpen(false);
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const DesktopPlayerBar(),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const _DesktopSidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSection = ref.watch(
      navigationProvider.select((s) => s.section),
    );
    final libraryTab = ref.watch(
      navigationProvider.select((s) => s.libraryTabIndex),
    );
    final hasDetail = ref.watch(
      navigationProvider.select((s) => s.canPopDetail),
    );
    final playlistsAsync = ref.watch(playlistsProvider);
    final quality = ref.watch(
      streamingQualityProvider.select((c) => c.activeQuality),
    );

    return SizedBox(
      width: 244,
      child: Column(
        children: [
          // Bloque superior: Marca + Inicio + Buscar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: MelodromeColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: MelodromeColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.graphic_eq_rounded,
                          color: Colors.black,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        AppConstants.appName,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                _SidebarNavTile(
                  icon: Icons.home_rounded,
                  label: 'Inicio',
                  selected:
                      !hasDetail && activeSection == PrimarySection.home,
                  onTap: () => ref
                      .read(navigationProvider.notifier)
                      .selectSection(PrimarySection.home),
                ),
                _SidebarNavTile(
                  icon: Icons.search_rounded,
                  label: 'Buscar',
                  selected:
                      !hasDetail && activeSection == PrimarySection.search,
                  onTap: () => ref
                      .read(navigationProvider.notifier)
                      .selectSection(PrimarySection.search),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Bloque inferior expandible: Tu Biblioteca + Playlists + Ajustes
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: MelodromeColors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SidebarNavTile(
                    icon: Icons.library_music_rounded,
                    label: 'Tu Biblioteca',
                    selected: !hasDetail &&
                        activeSection == PrimarySection.library &&
                        libraryTab != 1 &&
                        libraryTab != 3,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .selectSection(PrimarySection.library, libraryTab: 0),
                  ),
                  _SidebarNavTile(
                    icon: Icons.music_note_rounded,
                    label: 'Canciones',
                    selected: !hasDetail &&
                        activeSection == PrimarySection.library &&
                        libraryTab == 1,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .selectSection(PrimarySection.library, libraryTab: 1),
                  ),
                  _SidebarNavTile(
                    icon: Icons.favorite_rounded,
                    label: 'Canciones favoritas',
                    selected: !hasDetail &&
                        activeSection == PrimarySection.library &&
                        libraryTab == 3,
                    iconColor: MelodromeColors.accent,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .selectSection(PrimarySection.library, libraryTab: 3),
                  ),
                  _SidebarNavTile(
                    icon: Icons.playlist_play_rounded,
                    label: 'Playlists',
                    selected:
                        !hasDetail && activeSection == PrimarySection.playlists,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .selectSection(PrimarySection.playlists),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1),
                  ),
                  Expanded(
                    child: playlistsAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (_, _) => const SizedBox.shrink(),
                      data: (playlists) {
                        return ListView.builder(
                          itemCount: playlists.length,
                          itemBuilder: (context, index) {
                            final pl = playlists[index];
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                ref
                                    .read(navigationProvider.notifier)
                                    .openPlaylist(
                                      pl.id,
                                      name: pl.name,
                                      coverArtId: pl.coverArtId,
                                    );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                child: Text(
                                  pl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MelodromeColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  _SidebarNavTile(
                    icon: Icons.tune_rounded,
                    label: 'Ajustes · ${quality.format.toUpperCase()}',
                    selected:
                        !hasDetail && activeSection == PrimarySection.settings,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .selectSection(PrimarySection.settings),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? MelodromeColors.textPrimary
        : MelodromeColors.textSecondary;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? MelodromeColors.cardHover : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 21, color: iconColor ?? fg),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileSpotifyLayout extends ConsumerWidget {
  const _MobileSpotifyLayout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(navigationProvider.select((s) => s.section));

    return Scaffold(
      backgroundColor: MelodromeColors.surface,
      body: const SafeArea(
        bottom: false,
        child: _ActiveMainContent(),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MobileFloatingMiniPlayer(),
          NavigationBar(
            height: 62,
            backgroundColor: MelodromeColors.playerBar,
            indicatorColor: MelodromeColors.accent.withValues(alpha: 0.20),
            selectedIndex: section.index,
            onDestinationSelected: (idx) {
              ref
                  .read(navigationProvider.notifier)
                  .selectSection(PrimarySection.values[idx]);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(
                  Icons.home_rounded,
                  color: MelodromeColors.accent,
                ),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_rounded),
                selectedIcon: Icon(
                  Icons.search_rounded,
                  color: MelodromeColors.accent,
                ),
                label: 'Buscar',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(
                  Icons.library_music_rounded,
                  color: MelodromeColors.accent,
                ),
                label: 'Biblioteca',
              ),
              NavigationDestination(
                icon: Icon(Icons.queue_music_rounded),
                selectedIcon: Icon(
                  Icons.queue_music_rounded,
                  color: MelodromeColors.accent,
                ),
                label: 'Playlists',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_rounded),
                selectedIcon: Icon(
                  Icons.tune_rounded,
                  color: MelodromeColors.accent,
                ),
                label: 'Ajustes',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
