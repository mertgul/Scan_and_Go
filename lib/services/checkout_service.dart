import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/config/app_environment.dart';
import '../core/errors/app_exception.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/receipt.dart';
import '../models/store.dart';
import 'storage_service.dart';
import 'database_service.dart';
import 'checkout_security_validator.dart';
import 'gate_security_token_service.dart';
import 'server_checkout_service.dart';
import '../providers/auth/mock_auth_helper.dart';

class CheckoutService {
  static String calculateSecureChecksum(String payload) {
    return GateSecurityTokenService.calculateSignature(payload);
  }

  static Future<Receipt> performCheckout({
    required List<CartItem> items,
    required double subtotal,
    required double totalSavings,
    required double tax,
    required double total,
    required int totalItems,
    required bool isFreeGiftUnlocked,
    required DateTime? cartStartTime,
    required Store? activeStore,
    required Map<String, Map<String, dynamic>> activeStoreInventory,
    required String paymentMethod,
    double loyaltyDiscount = 0.0,
    int loyaltyPointsUsed = 0,
    double promoDiscountPercent = 0.0,
    String? promoCode,
    bool preferServerCheckout = true,
  }) async {
    // 0. Öncelikli Güvenli Sunucu Doğrulaması (Firebase Cloud Functions)
    if (preferServerCheckout && items.isNotEmpty) {
      try {
        final serverReceipt = await ServerCheckoutService.checkoutOnServer(
          items: items,
          activeStore: activeStore,
          paymentMethod: paymentMethod,
          promoCode: promoCode,
          loyaltyPointsToUse: loyaltyPointsUsed,
          cartStartTime: cartStartTime,
          isFreeGiftUnlocked: isFreeGiftUnlocked,
        );

        // Sunucu fişini yerel depolamaya kaydet
        await StorageService.saveReceipt(serverReceipt);

        // Yerel bellek envanterini senkronize et
        for (var item in items) {
          if (activeStore != null && activeStoreInventory.containsKey(item.product.id)) {
            final currentStock = activeStoreInventory[item.product.id]?['stockQuantity'] ?? 0;
            activeStoreInventory[item.product.id]!['stockQuantity'] = max(0, currentStock - item.quantity);
          } else {
            final localProduct = DatabaseService.getProductByBarcode(item.product.barcode);
            if (localProduct != null) {
              final updatedProduct = localProduct.copyWith(
                stockQuantity: max(0, localProduct.stockQuantity - item.quantity),
              );
              await DatabaseService.updateProduct(updatedProduct);
            }
          }
        }
        return serverReceipt;
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        // İş mantığı veya sunucu güvenlik reddi hatalarında yerel fallback'e GEÇME; hatayı yukarı fırlat!
        final isSecurityOrBusinessRejection = errStr.contains('yetersiz') ||
            errStr.contains('bakiye') ||
            errStr.contains('insufficient') ||
            errStr.contains('failed-precondition') ||
            errStr.contains('unauthenticated') ||
            errStr.contains('permission-denied') ||
            errStr.contains('katalogda kay') ||
            errStr.contains('not-found');

        if (isSecurityOrBusinessRejection) {
          debugPrint('[CheckoutService] Sunucu işlemi güvenlik/iş kuralı nedeniyle reddetti ($e). Fallback engellendi.');
          rethrow;
        }

        if (AppEnvironment.isProduction) {
          throw SecurityValidationException(
            'Sunucu bağlantısı sağlanamadığı için ödeme ve çıkış QR kodu doğrulanamadı. Lütfen internet bağlantınızı kontrol edip tekrar deneyin.',
            code: 'SERVER_CHECKOUT_REQUIRED',
          );
        }

        debugPrint('[CheckoutService] Sunucu doğrulaması ağ/bağlantı nedeniyle çağrılamadı ($e). Dev/Staging yerel fallback devreye giriyor.');
      }
    }

    // 1. Güvenlik ve Fiyat Doğrulama: İstemci toplamını resmi fiyatlarla doğrula (Offline / Yerel Fallback)
    final verified = CheckoutSecurityValidator.validateAndRecalculate(
      items: items,
      clientSubtotal: subtotal,
      clientTotal: total,
      promoDiscountPercent: promoDiscountPercent,
      loyaltyDiscount: loyaltyDiscount,
      activeStore: activeStore,
      activeStoreInventory: activeStoreInventory,
    );

    final random = Random();
    final receiptId = 'SG-${DateTime.now().millisecondsSinceEpoch}-${random.nextInt(900) + 100}';
    final uid = FirebaseAuth.instance.currentUser?.uid;

    final finalReceiptItems = List<CartItem>.from(verified.verifiedItems);
    if (isFreeGiftUnlocked) {
      final giftProduct = Product(
        id: 'gift_choco',
        barcode: '8690637504600',
        name: 'Free Gift Chocolate',
        turkishName: 'Hediye Çikolata',
        description: 'Free Gift Chocolate earned through campaign milestones!',
        turkishDescription: 'Kampanya hedeflerine ulaşarak kazanılan Ücretsiz Hediye Çikolata!',
        price: 0.0,
        costPrice: 0.0,
        imageUrl: 'https://images.unsplash.com/photo-1606313564200-e75d5e30476c?w=400&q=80',
        category: 'Snacks',
        turkishCategory: 'Atıştırmalık',
        discountPrice: 0.0,
        stockQuantity: 9999,
      );
      finalReceiptItems.add(CartItem(product: giftProduct, quantity: 1));
    }
    // Sunucu doğrulaması olmayan çevrimdışı dev/staging fişlerinde istemcinin kendi kendine
    // 'VERIFIED_EXIT' (denetimsiz çıkış) kararı vermesini önlemek için denetim zorunludur.
    const auditStatus = 'pending';
    const statusPrefix = 'AUDIT_REQUIRED';
    final qrData = GateSecurityTokenService.generateGateToken(
      statusPrefix: statusPrefix,
      receiptId: receiptId,
      validDuration: const Duration(minutes: 2),
    );

    final finalTotal = verified.verifiedTotal;
    final pointsEarned = (finalTotal * 0.01).floor();

    final receipt = Receipt(
      id: receiptId,
      date: DateTime.now(),
      items: finalReceiptItems,
      subtotal: verified.verifiedSubtotal,
      savings: verified.verifiedSavings,
      tax: verified.verifiedTax,
      totalAmount: finalTotal,
      paymentMethod: loyaltyPointsUsed > 0 ? '$paymentMethod + Puan' : paymentMethod,
      qrData: qrData,
      userId: uid,
      storeId: activeStore?.id,
      auditStatus: auditStatus,
      loyaltyDiscount: loyaltyDiscount,
      loyaltyPointsUsed: loyaltyPointsUsed,
    );

    await StorageService.saveReceipt(receipt);

    // 2. Atomik Firestore Transaction ile Stok Kontrolü ve Düşümü
    try {
      await CheckoutSecurityValidator.executeAtomicStockDeduction(
        firestore: FirebaseFirestore.instance,
        items: items,
        activeStore: activeStore,
      );
    } catch (e) {
      debugPrint('Firestore atomic stock deduction error: $e');
    }

    // Yerel bellek stoklarını güncelle
    for (var item in items) {
      if (activeStore != null && activeStoreInventory.containsKey(item.product.id)) {
        final currentStock = activeStoreInventory[item.product.id]?['stockQuantity'] ?? 0;
        activeStoreInventory[item.product.id]!['stockQuantity'] = max(0, currentStock - item.quantity);
      } else {
        final localProduct = DatabaseService.getProductByBarcode(item.product.barcode);
        if (localProduct != null) {
          final updatedProduct = localProduct.copyWith(
            stockQuantity: max(0, localProduct.stockQuantity - item.quantity),
          );
          await DatabaseService.updateProduct(updatedProduct);
        }
      }
    }
    
    if (uid != null) {
      if (uid.startsWith('mock_')) {
        final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final userSnapshot = await transaction.get(userRef);
          if (userSnapshot.exists) {
            final email = userSnapshot.data()?['email'] as String?;
            final currentPoints = (userSnapshot.data()?['loyaltyPoints'] ?? 0) as int;
            final updatedPoints = max(0, currentPoints - loyaltyPointsUsed + pointsEarned);
            transaction.update(userRef, {'loyaltyPoints': updatedPoints});
            if (email != null) {
              await MockAuthHelper.savePoints(email, updatedPoints);
            }
          }
        }).catchError((e) {
          debugPrint('Transaction to update mock loyalty points failed: $e');
        });
      } else {
        final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final userSnapshot = await transaction.get(userRef);
          if (userSnapshot.exists) {
            final currentPoints = (userSnapshot.data()?['loyaltyPoints'] ?? 0) as int;
            final updatedPoints = max(0, currentPoints - loyaltyPointsUsed + pointsEarned);
            transaction.update(userRef, {'loyaltyPoints': updatedPoints});
          }
        }).catchError((e) {
          debugPrint('Transaction to update loyalty points failed: $e');
        });
      }
    }

    // Not: Firestore `receipts` koleksiyonuna doğrudan istemciden yazma (`allow create: if false`)
    // güvenlik kuralları gereği kapalıdır; çevrimdışı dev fişleri yalnızca yerel depoda tutulur.
    return receipt;
  }
}
