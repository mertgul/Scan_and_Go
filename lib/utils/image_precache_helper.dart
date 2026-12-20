import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/database_service.dart';

class ImagePrecacheHelper {
  static bool _hasPrecached = false;

  /// Precaches all products' images currently loaded in the database into memory and disk cache.
  static void precacheProductImages(BuildContext context) {
    if (_hasPrecached) return;
    if (DatabaseService.products.isEmpty) return;
    
    // We set this to true to avoid duplicate precaching triggers.
    _hasPrecached = true;

    for (var product in DatabaseService.products) {
      if (product.imageUrl.isNotEmpty) {
        precacheImage(
          CachedNetworkImageProvider(product.imageUrl),
          context,
        ).catchError((e) {
          debugPrint('Failed to precache cached product image: ${product.imageUrl}, error: $e');
        });
      }
    }
  }

  /// Reset the helper state if products list updates or needs a reload.
  static void reset() {
    _hasPrecached = false;
  }
}
