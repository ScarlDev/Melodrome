import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core_providers.dart';

enum PrimarySection {
  home,
  search,
  library,
  playlists,
  settings,
}

enum DetailKind {
  album,
  artist,
  playlist,
}

class DetailRoute {
  const DetailRoute({
    required this.kind,
    required this.id,
    this.titleHint,
    this.coverArtIdHint,
  });

  const DetailRoute.album(
    String id, {
    String? titleHint,
    String? coverArtIdHint,
  }) : this(
          kind: DetailKind.album,
          id: id,
          titleHint: titleHint,
          coverArtIdHint: coverArtIdHint,
        );

  const DetailRoute.artist(
    String id, {
    String? titleHint,
    String? coverArtIdHint,
  }) : this(
          kind: DetailKind.artist,
          id: id,
          titleHint: titleHint,
          coverArtIdHint: coverArtIdHint,
        );

  const DetailRoute.playlist(
    String id, {
    String? titleHint,
    String? coverArtIdHint,
  }) : this(
          kind: DetailKind.playlist,
          id: id,
          titleHint: titleHint,
          coverArtIdHint: coverArtIdHint,
        );

  final DetailKind kind;
  final String id;
  final String? titleHint;
  final String? coverArtIdHint;
}

class NavigationState {
  const NavigationState({
    this.section = PrimarySection.home,
    this.detailStack = const [],
    this.isQueuePanelOpen = false,
    this.libraryTabIndex = 0,
  });

  final PrimarySection section;
  final List<DetailRoute> detailStack;
  final bool isQueuePanelOpen;
  final int libraryTabIndex;

  DetailRoute? get activeDetail =>
      detailStack.isEmpty ? null : detailStack.last;

  bool get canPopDetail => detailStack.isNotEmpty;

  NavigationState copyWith({
    PrimarySection? section,
    List<DetailRoute>? detailStack,
    bool? isQueuePanelOpen,
    int? libraryTabIndex,
  }) {
    return NavigationState(
      section: section ?? this.section,
      detailStack: detailStack ?? this.detailStack,
      isQueuePanelOpen: isQueuePanelOpen ?? this.isQueuePanelOpen,
      libraryTabIndex: libraryTabIndex ?? this.libraryTabIndex,
    );
  }
}

class NavigationController extends Notifier<NavigationState> {
  @override
  NavigationState build() {
    ref.listen(
      authControllerProvider.select((s) => s.isAuthenticated),
      (prev, isAuth) {
        if (prev == true && !isAuth) {
          state = const NavigationState();
        }
      },
    );
    return const NavigationState();
  }

  void selectSection(PrimarySection section, {int? libraryTab}) {
    state = state.copyWith(
      section: section,
      detailStack: const [],
      libraryTabIndex: libraryTab ?? state.libraryTabIndex,
    );
  }

  void openAlbum(String albumId, {String? title, String? coverArtId}) {
    _pushDetail(
      DetailRoute.album(
        albumId,
        titleHint: title,
        coverArtIdHint: coverArtId,
      ),
    );
  }

  void openArtist(String artistId, {String? name, String? coverArtId}) {
    _pushDetail(
      DetailRoute.artist(
        artistId,
        titleHint: name,
        coverArtIdHint: coverArtId,
      ),
    );
  }

  void openPlaylist(String playlistId, {String? name, String? coverArtId}) {
    _pushDetail(
      DetailRoute.playlist(
        playlistId,
        titleHint: name,
        coverArtIdHint: coverArtId,
      ),
    );
  }

  void _pushDetail(DetailRoute route) {
    final current = state.activeDetail;
    if (current != null &&
        current.kind == route.kind &&
        current.id == route.id) {
      return;
    }
    state = state.copyWith(
      detailStack: List<DetailRoute>.unmodifiable([...state.detailStack, route]),
    );
  }

  bool popDetail() {
    if (state.detailStack.isEmpty) return false;
    final next = state.detailStack.sublist(0, state.detailStack.length - 1);
    state = state.copyWith(detailStack: List<DetailRoute>.unmodifiable(next));
    return true;
  }

  void toggleQueuePanel() {
    state = state.copyWith(isQueuePanelOpen: !state.isQueuePanelOpen);
  }

  void setQueuePanelOpen(bool open) {
    if (state.isQueuePanelOpen == open) return;
    state = state.copyWith(isQueuePanelOpen: open);
  }

  void setLibraryTab(int index) {
    state = state.copyWith(libraryTabIndex: index);
  }
}

final navigationProvider =
    NotifierProvider<NavigationController, NavigationState>(
      NavigationController.new,
    );
