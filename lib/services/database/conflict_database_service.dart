import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../models/product.dart';

class ConflictDatabaseService {
  static final _firestore = FirebaseFirestore.instance;
  static final _productsCollection = _firestore.collection('products');
  static final _storesCollection = _firestore.collection('stores');

  static Future<List<Map<String, dynamic>>> getStockConflicts(List<Product> products) async {
    List<Map<String, dynamic>> conflicts = [];

    // 1. Check global products
    try {
      final snapshot = await _productsCollection.where('stockQuantity', isLessThan: 0).get();
      for (var doc in snapshot.docs) {
        final data = doc.data();
        conflicts.add({
          'type': 'global',
          'id': doc.id,
          'barcode': data['barcode'] ?? '',
          'name': data['name'] ?? '',
          'turkishName': data['turkishName'] ?? '',
          'stockQuantity': data['stockQuantity'] ?? 0,
          'storeId': null,
          'storeName': 'Global Inventory',
        });
      }
    } catch (e) {
      debugPrint('Error getting global conflicts: $e');
    }

    // 2. Check store inventories
    try {
      final storesSnapshot = await _storesCollection.get();
      for (var storeDoc in storesSnapshot.docs) {
        final storeData = storeDoc.data();
        final storeName = storeData['name'] ?? 'Store';
        final storeId = storeDoc.id;

        final invSnapshot = await _firestore
            .collection('stores')
            .doc(storeId)
            .collection('inventory')
            .where('stockQuantity', isLessThan: 0)
            .get();

        for (var doc in invSnapshot.docs) {
          final data = doc.data();
          Product? globalProd;
          try {
            globalProd = products.firstWhere((p) => p.id == doc.id);
          } catch (_) {}

          conflicts.add({
            'type': 'store',
            'id': doc.id,
            'barcode': globalProd?.barcode ?? '',
            'name': globalProd?.name ?? 'Unknown Product',
            'turkishName': globalProd?.turkishName ?? 'Bilinmeyen Ürün',
            'stockQuantity': data['stockQuantity'] ?? 0,
            'storeId': storeId,
            'storeName': storeName,
          });
        }
      }
    } catch (e) {
      debugPrint('Error getting store inventory conflicts: $e');
    }

    return conflicts;
  }

  static Future<void> updateStoreInventoryStock(String storeId, String productId, int newStock) async {
    try {
      await _firestore
          .collection('stores')
          .doc(storeId)
          .collection('inventory')
          .doc(productId)
          .update({'stockQuantity': newStock});
    } catch (e) {
      debugPrint('Error updating store inventory stock: $e');
    }
  }
}
