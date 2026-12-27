import 'package:flutter/painting.dart';

import '../config/app_constants.dart';

/// Ajustes globales para mantener el consumo de RAM dentro del presupuesto.
abstract final class MemoryTuning {
  static void configureImageCache() {
    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSizeBytes = AppConstants.maxImageCacheBytes;
    cache.maximumSize = AppConstants.maxImageCacheCount;
  }

  static void clearImageCache() {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
  }
}
