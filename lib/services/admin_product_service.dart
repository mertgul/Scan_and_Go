import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import '../models/store.dart';
import '../providers/localization_provider.dart';
import '../core/logging/telemetry_service.dart';
import '../core/network/rate_limiter.dart';
import 'database_service.dart';

class AdminProductService {
  /// Barkod sorgusunu OpenFoodFacts üzerinden yapar.
  ///
  /// İstekler [ApiRateLimiters.openFoodFacts] token bucket'ından geçirilir.
  /// Limit aşılırsa [RateLimitExceededException] yeniden fırlatılır; böylece
  /// çağıran ekran kullanıcıya anlaşılır bir bekleme mesajı gösterebilir.
  static Future<Map<String, String>?> queryBarcodeApi(String barcode) async {
    try {
      final res = await rateLimitedGet(
        limiter: ApiRateLimiters.openFoodFacts,
        uri: Uri.parse(
          'https://world.openfoodfacts.org/api/v2/product/$barcode.json',
        ),
        timeout: const Duration(seconds: 8),
        headers: const {'Accept': 'application/json'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['status'] == 1 && data['product'] != null) {
          final p = data['product'];
          final name = p['product_name'] ?? p['product_name_tr'] ?? p['product_name_en'] ?? '';
          final brands = p['brands'] ?? '';
          final category = p['categories_tags'] != null && (p['categories_tags'] as List).isNotEmpty
              ? (p['categories_tags'][0] as String).replaceAll('en:', '').replaceAll('tr:', '')
              : 'Soda';
          final imgUrl = p['image_front_url'] ?? p['image_url'] ?? '';

          return {
            'name': name as String,
            'brands': brands as String,
            'category': category,
            'imgUrl': imgUrl as String,
          };
        }
      }
    } on RateLimitExceededException {
      rethrow;
    } catch (e) {
      debugPrint('Error queryBarcodeApi: $e');
    }
    return null;
  }

  static Future<void> triggerEslWebhook(Product product, Product? originalProduct, LocalizationProvider localization, BuildContext context) async {
    final oldPrice = originalProduct != null ? (originalProduct.discountPrice ?? originalProduct.price) : 0.0;
    final newPrice = product.discountPrice ?? product.price;

    try {
      TelemetryService.logInfo(
        'AdminProductService',
        'ESL Etiket Fiyat Güncellemesi Tetiklendi',
        metadata: {
          'event': 'ESL_PRICE_UPDATE',
          'productId': product.id,
          'barcode': product.barcode,
          'oldPrice': oldPrice,
          'newPrice': newPrice,
        },
      );

      if (context.mounted) {
        final isTr = localization.isTurkish;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.bolt, color: Colors.amber),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isTr ? 'ESL Etiketi Güncellendi (Yerel/Güvenli)' : 'ESL Tag Updated (Secure/Local)',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        isTr 
                          ? '${product.turkishName}: ${oldPrice.toStringAsFixed(2)} TL ➔ ${newPrice.toStringAsFixed(2)} TL'
                          : '${product.name}: ${oldPrice.toStringAsFixed(2)} TL ➔ ${newPrice.toStringAsFixed(2)} TL',
                        style: GoogleFonts.outfit(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.teal.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('ESL Webhook internal error: $e');
    }
  }

  static Future<void> saveProductToDatabase({
    required Product product,
    required Product? originalProduct,
    required List<Store> allStores,
    required List<String> selectedStoreIds,
  }) async {
    // 1. Add/Update global product collection
    if (originalProduct == null) {
      await DatabaseService.addProduct(product);
    } else {
      await DatabaseService.updateProduct(product);
    }

    // 2. Add/Update or Delete from store inventories
    for (var store in allStores) {
      final storeProductRef = FirebaseFirestore.instance
          .collection('stores')
          .doc(store.id)
          .collection('inventory')
          .doc(product.id);

      if (selectedStoreIds.contains(store.id)) {
        await storeProductRef.set({
          'stockQuantity': product.stockQuantity,
          'price': product.price,
          'costPrice': product.costPrice,
          if (product.discountPrice != null) 'discountPrice': product.discountPrice,
        }, SetOptions(merge: true));
      } else {
        final doc = await storeProductRef.get();
        if (doc.exists) {
          await storeProductRef.delete();
        }
      }
    }
  }
}
