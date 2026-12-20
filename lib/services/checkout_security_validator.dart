import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/errors/app_exception.dart';
import '../core/logging/telemetry_service.dart';
import '../models/cart_item.dart';
import '../models/store.dart';
import '../models/product.dart';
import '../data/datasources/local/local_storage_engine.dart';
import 'database_service.dart';
import 'weighing_barcode_parser.dart';

class VerifiedCartCalculation {
  final double verifiedSubtotal;
  final double verifiedSavings;
  final double verifiedTax;
  final double verifiedTotal;
  final List<CartItem> verifiedItems;

  VerifiedCartCalculation({
    required this.verifiedSubtotal,
    required this.verifiedSavings,
    required this.verifiedTax,
    required this.verifiedTotal,
    required this.verifiedItems,
  });
}

/// İstemci taraflı fiyat ve stok manipülasyonlarını önleyen
/// ve Firestore seviyesinde atomik doğrulama yapan Güvenlik Doğrulayıcısı.
class CheckoutSecurityValidator {
  /// İstemcinin gönderdiği sepeti ve toplamları resmi veritabanı fiyatlarıyla tekrar hesaplar.
  /// Herhangi bir fiyat tahrifatı (Price Tampering) tespit edilirse SecurityValidationException fırlatır.
  static VerifiedCartCalculation validateAndRecalculate({
    required List<CartItem> items,
    required double clientSubtotal,
    required double clientTotal,
    required double promoDiscountPercent,
    required double loyaltyDiscount,
    required Store? activeStore,
    required Map<String, Map<String, dynamic>> activeStoreInventory,
  }) {
    if (items.isEmpty) {
      throw SecurityValidationException('Sepet boş olamaz.', code: 'EMPTY_CART');
    }

    double verifiedSubtotal = 0.0;
    double verifiedProductSavings = 0.0;
    final List<CartItem> verifiedItems = [];

    for (var item in items) {
      if (item.quantity <= 0) {
        throw SecurityValidationException('Geçersiz ürün miktarı: ${item.quantity}', code: 'INVALID_QUANTITY');
      }

      // Resmi ürünü veritabanından bul ve yetkisiz ürünleri reddet
      Product? officialBaseProduct = DatabaseService.getProductByBarcode(item.product.barcode) ??
          LocalStorageEngine.getProductByBarcode(item.product.barcode);

      if (officialBaseProduct == null && WeighingBarcodeParser.isWeighingBarcode(item.product.barcode)) {
        final catalogProducts = <Product>[
          ...DatabaseService.products,
          ...LocalStorageEngine.getAllProducts(),
        ];
        officialBaseProduct = WeighingBarcodeParser.parse(
          item.product.barcode,
          availableProducts: catalogProducts,
        )?.product;
      }

      if (officialBaseProduct == null) {
        throw SecurityValidationException(
          'Geçersiz veya veritabanında bulunmayan ürün: ${item.product.name} (Barkod: ${item.product.barcode})',
          code: 'UNKNOWN_PRODUCT',
        );
      }
      
      double unitPrice;
      double? discountPrice;

      // Şube bazlı dinamik fiyat kontrolü
      if (activeStore != null && activeStoreInventory.containsKey(officialBaseProduct.id)) {
        final storeData = activeStoreInventory[officialBaseProduct.id]!;
        unitPrice = (storeData['price'] as num?)?.toDouble() ?? officialBaseProduct.price;
        discountPrice = storeData['discountPrice'] != null
            ? (storeData['discountPrice'] as num).toDouble()
            : officialBaseProduct.discountPrice;
      } else {
        unitPrice = officialBaseProduct.price;
        discountPrice = officialBaseProduct.discountPrice;
      }

      // Tartılı ürün gramaj doğrulaması
      if (item.product.isWeighted && item.product.weightGrams != null) {
        final weightKg = item.product.weightGrams! / 1000.0;
        unitPrice = double.parse((officialBaseProduct.effectivePrice * weightKg).toStringAsFixed(2));
        discountPrice = null;
      }

      final double effectivePrice = discountPrice ?? unitPrice;
      final double originalLineTotal = unitPrice * item.quantity;
      final double effectiveLineTotal = effectivePrice * item.quantity;
      final double lineSavings = originalLineTotal - effectiveLineTotal;

      verifiedSubtotal += originalLineTotal;
      verifiedProductSavings += lineSavings;

      final verifiedProd = officialBaseProduct.copyWith(
        price: unitPrice,
        discountPrice: discountPrice,
        weightGrams: item.product.weightGrams,
        isWeighted: item.product.isWeighted,
      );

      verifiedItems.add(CartItem(product: verifiedProd, quantity: item.quantity));
    }

    // Promosyon indirimi hesaplama
    final priceAfterProductDiscounts = verifiedSubtotal - verifiedProductSavings;
    final promoSavings = priceAfterProductDiscounts * max(0.0, min(1.0, promoDiscountPercent));
    final totalSavings = verifiedProductSavings + promoSavings;
    final tax = max(0.0, (verifiedSubtotal - totalSavings) * 0.10);
    final calculatedFinalTotal = max(0.0, (verifiedSubtotal - totalSavings + tax) - loyaltyDiscount);

    // İstemci toplamı ile sunucu hesabı karşılaştırması (Kuruş yuvarlama toleransı: 0.05 TL)
    final double priceDiff = (clientTotal - calculatedFinalTotal).abs();
    if (priceDiff > 0.05) {
      TelemetryService.logSecurity(
        'CheckoutSecurityValidator',
        'Fiyat tahrifatı şüphesi tespit edildi!',
        metadata: {
          'clientSubtotal': clientSubtotal,
          'clientTotal': clientTotal,
          'verifiedSubtotal': verifiedSubtotal,
          'calculatedFinalTotal': calculatedFinalTotal,
          'difference': priceDiff,
        },
      );

      throw SecurityValidationException(
        'Fiyat doğrulama hatası: Sepet toplamı sunucu verileriyle eşleşmiyor.',
        code: 'PRICE_MISMATCH',
        details: {
          'clientTotal': clientTotal,
          'verifiedTotal': calculatedFinalTotal,
          'difference': priceDiff,
        },
      );
    }

    return VerifiedCartCalculation(
      verifiedSubtotal: double.parse(verifiedSubtotal.toStringAsFixed(2)),
      verifiedSavings: double.parse((totalSavings + loyaltyDiscount).toStringAsFixed(2)),
      verifiedTax: double.parse(tax.toStringAsFixed(2)),
      verifiedTotal: double.parse(calculatedFinalTotal.toStringAsFixed(2)),
      verifiedItems: verifiedItems,
    );
  }

  /// Firestore Transaction kullanarak stokları atomik olarak kontrol eder ve düşer.
  /// Başka bir müşteri eş zamanlı satın alıp stoğu bitirdiyse yarış durumunu (Race Condition) önler.
  static Future<void> executeAtomicStockDeduction({
    required FirebaseFirestore firestore,
    required List<CartItem> items,
    required Store? activeStore,
  }) async {
    await firestore.runTransaction((transaction) async {
      // 1. Aşama: Tüm ürünlerin anlık stoklarını Transaction içinde oku
      final List<Map<String, dynamic>> pendingUpdates = [];

      for (var item in items) {
        DocumentReference<Map<String, dynamic>> productDocRef;
        if (activeStore != null) {
          productDocRef = firestore
              .collection('stores')
              .doc(activeStore.id)
              .collection('inventory')
              .doc(item.product.id);
        } else {
          productDocRef = firestore.collection('products').doc(item.product.id);
        }

        final snapshot = await transaction.get(productDocRef);
        int currentStock = 10;

        if (snapshot.exists && snapshot.data() != null) {
          currentStock = (snapshot.data()!['stockQuantity'] as num?)?.toInt() ?? 0;
        }

        // Stok kontrolü (Tartılı / sınırsız ürünler hariç)
        if (!item.product.isWeighted && currentStock < item.quantity) {
          throw InsufficientStockException(
            productId: item.product.id,
            availableStock: currentStock,
            requestedStock: item.quantity,
            message: '${item.product.turkishName} için yetersiz stok! (Mevcut: $currentStock)',
          );
        }

        pendingUpdates.add({
          'ref': productDocRef,
          'newStock': max(0, currentStock - item.quantity),
          'exists': snapshot.exists,
          'product': item.product,
        });
      }

      // 2. Aşama: Tüm stokları atomik olarak güncelle
      for (var update in pendingUpdates) {
        final ref = update['ref'] as DocumentReference<Map<String, dynamic>>;
        final newStock = update['newStock'] as int;
        final bool exists = update['exists'] as bool;
        final prod = update['product'] as Product;

        if (exists) {
          transaction.update(ref, {'stockQuantity': newStock});
        } else {
          transaction.set(ref, {
            'stockQuantity': newStock,
            'price': prod.price,
            'costPrice': prod.costPrice,
          });
        }
      }
    });

    TelemetryService.logInfo('CheckoutSecurityValidator', '${items.length} ürün için atomik stok düşümü tamamlandı.');
  }
}
