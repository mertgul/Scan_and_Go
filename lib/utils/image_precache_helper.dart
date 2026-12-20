import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/utils/image_url_utils.dart';
import '../services/database_service.dart';
import '../widgets/app_cached_image.dart';

class ImagePrecacheHelper {
  static bool _hasPrecached = false;
  static bool _isPrecaching = false;

  /// Görünür ana sayfa görsellerini boğmamak için ürün görsellerini
  /// küçük gruplar halinde (batch) normalize ederek arka planda önbelleğe alır.
  static void precacheProductImages(BuildContext context) {
    if (_hasPrecached || _isPrecaching) return;
    final products = DatabaseService.products;
    if (products.isEmpty) return;

    final urls = <String>[];
    for (final product in products) {
      final normalized = normalizeImageUrl(product.imageUrl);
      if (normalized.startsWith('http://') || normalized.startsWith('https://')) {
        urls.add(normalized);
        if (urls.length >= 12) break;
      }
    }
    if (urls.isEmpty) return;

    _isPrecaching = true;
    _precacheInBatches(context, urls);
  }

  static Future<void> _precacheInBatches(BuildContext context, List<String> urls) async {
    int successCount = 0;
    const int batchSize = 3;

    try {
      for (int i = 0; i < urls.length; i += batchSize) {
        if (!context.mounted) return;
        final end = (i + batchSize < urls.length) ? i + batchSize : urls.length;
        final batch = urls.sublist(i, end);

        await Future.wait(
          batch.map((url) async {
            if (!context.mounted) return;
            try {
              await precacheImage(
                CachedNetworkImageProvider(
                  url,
                  headers: AppCachedImage.defaultHttpHeaders,
                ),
                context,
              );
              successCount += 1;
            } catch (e) {
              debugPrint('Failed to precache cached product image: $url, error: $e');
            }
          }),
        );
      }

      if (successCount > 0) {
        _hasPrecached = true;
      }
    } finally {
      _isPrecaching = false;
    }
  }

  /// Reset the helper state if products list updates or needs a reload.
  static void reset() {
    _hasPrecached = false;
    _isPrecaching = false;
  }
}
