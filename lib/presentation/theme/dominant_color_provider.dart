import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/core_providers.dart';
import 'melodrome_theme.dart';

/// Caché LRU ultraligera (máx. 64 entradas) para colores dominantes de carátulas.
/// Decodifica únicamente una miniatura 32x32 (~4 KB) para evitar picos de RAM.
final class DominantColorCache {
  static final LinkedHashMap<String, Color> _lru =
      LinkedHashMap<String, Color>();
  static const int _maxEntries = 64;

  static Color? getCached(String coverArtId) => _lru[coverArtId];

  static Future<Color> resolve({
    required String? coverArtId,
    required String? imageUrl,
  }) async {
    if (coverArtId == null ||
        coverArtId.isEmpty ||
        imageUrl == null ||
        imageUrl.isEmpty) {
      return MelodromeColors.elevated;
    }

    final hit = _lru.remove(coverArtId);
    if (hit != null) {
      _lru[coverArtId] = hit;
      return hit;
    }

    try {
      final provider = ResizeImage(
        NetworkImage(imageUrl),
        width: 32,
        height: 32,
      );
      final scheme = await ColorScheme.fromImageProvider(
        provider: provider,
        brightness: Brightness.dark,
      );
      final dominant = Color.lerp(
            scheme.primaryContainer,
            scheme.primary,
            0.35,
          ) ??
          MelodromeColors.elevated;

      if (_lru.length >= _maxEntries) {
        _lru.remove(_lru.keys.first);
      }
      _lru[coverArtId] = dominant;
      return dominant;
    } catch (_) {
      return MelodromeColors.elevated;
    }
  }
}

/// Proveedor reactivo de color dominante por `coverArtId`.
final dominantCoverColorProvider =
    FutureProvider.autoDispose.family<Color, String?>((ref, coverArtId) async {
      if (coverArtId == null || coverArtId.isEmpty) {
        return MelodromeColors.elevated;
      }
      final cached = DominantColorCache.getCached(coverArtId);
      if (cached != null) return cached;

      final repo = ref.watch(musicRepositoryProvider);
      final url = repo.listCoverArtUrl(coverArtId);
      return DominantColorCache.resolve(
        coverArtId: coverArtId,
        imageUrl: url,
      );
    });
