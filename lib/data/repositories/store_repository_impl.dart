import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_store_repository.dart';
import '../../models/store.dart';
import '../../models/product.dart';
import '../datasources/local/local_storage_engine.dart';

/// Clean Architecture uyumlu StoreRepository implementasyonu.
/// Çevrimdışı öncelikli (Offline-First) ve RAM indeksli çalışır.
class StoreRepositoryImpl implements IStoreRepository {
  final FirebaseFirestore? _firestoreInstance;

  StoreRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _storesCollection => _firestore.collection('stores');

  static final List<Store> _defaultInitialStores = [
    Store(
      id: 'store_kadikoy',
      name: 'Kadıköy Şubesi',
      address: 'Caferağa Mah. Mühürdar Cad. No:12 Kadıköy / İstanbul',
      latitude: 40.9901,
      longitude: 29.0285,
      radiusInMeters: 50.0,
    ),
    Store(
      id: 'store_besiktas',
      name: 'Beşiktaş Şubesi',
      address: 'Sinanpaşa Mah. Şair Nedim Cad. No:45 Beşiktaş / İstanbul',
      latitude: 41.0428,
      longitude: 29.0077,
      radiusInMeters: 50.0,
    ),
  ];

  @override
  Future<List<Store>> getStores({bool forceRefresh = false}) async {
    final cached = LocalStorageEngine.getAllStores();
    if (cached.isNotEmpty && !forceRefresh) {
      _syncStoresWithServer();
      return cached;
    }

    try {
      final snapshot = await _storesCollection
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      if (snapshot.docs.isNotEmpty) {
        final stores = snapshot.docs.map((doc) => Store.fromMap(doc.data())).toList();
        await LocalStorageEngine.saveStores(stores);
        return stores;
      }
    } catch (e) {
      TelemetryService.logWarning('StoreRepository', 'Sunucudan şubeler çekilemedi: $e');
    }

    if (cached.isNotEmpty) return cached;

    // Hiç kayıt yoksa varsayılan şubeleri kaydet ve dön
    await LocalStorageEngine.saveStores(_defaultInitialStores);
    return _defaultInitialStores;
  }

  Future<void> _syncStoresWithServer() async {
    try {
      final snapshot = await _storesCollection
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
      if (snapshot.docs.isNotEmpty) {
        final serverStores = snapshot.docs.map((doc) => Store.fromMap(doc.data())).toList();
        await LocalStorageEngine.saveStores(serverStores);
        TelemetryService.logDebug('StoreRepository', 'Şubeler sunucuyla senkronize edildi.');
      }
    } catch (_) {}
  }

  @override
  Future<Map<String, Map<String, dynamic>>> getStoreInventory(String storeId) async {
    try {
      final snapshot = await _storesCollection
          .doc(storeId)
          .collection('inventory')
          .get()
          .timeout(const Duration(seconds: 3));
      final Map<String, Map<String, dynamic>> map = {};
      for (var doc in snapshot.docs) {
        map[doc.id] = doc.data();
      }
      return map;
    } catch (e) {
      TelemetryService.logWarning('StoreRepository', 'Şube ($storeId) envanteri çekilemedi: $e');
      return {};
    }
  }

  @override
  Future<void> updateStoreInventoryStock(String storeId, String productId, int newStock) async {
    try {
      await _storesCollection
          .doc(storeId)
          .collection('inventory')
          .doc(productId)
          .set({'stockQuantity': newStock}, SetOptions(merge: true));
      TelemetryService.logInfo('StoreRepository', 'Şube ($storeId) ürün ($productId) stoku güncellendi: $newStock');
    } catch (e) {
      TelemetryService.logError('StoreRepository', 'Şube envanter güncelleme hatası', error: e);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getStockConflicts(List<Product> products) async {
    List<Map<String, dynamic>> conflicts = [];

    // 1. Global ürünlerdeki negatif veya tutarsız stok kontrolü
    try {
      final snapshot = await _firestore.collection('products').where('stockQuantity', isLessThan: 0).get();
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
      TelemetryService.logWarning('StoreRepository', 'Global stok çakışması sorgulama hatası: $e');
    }

    // 2. Şube envanterlerindeki negatif stok kontrolü
    try {
      final stores = await getStores();
      for (var store in stores) {
        final invSnapshot = await _storesCollection
            .doc(store.id)
            .collection('inventory')
            .where('stockQuantity', isLessThan: 0)
            .get();

        for (var doc in invSnapshot.docs) {
          final data = doc.data();
          Product? matchedProduct;
          try {
            matchedProduct = products.firstWhere((p) => p.id == doc.id);
          } catch (_) {}

          conflicts.add({
            'type': 'store',
            'id': doc.id,
            'barcode': matchedProduct?.barcode ?? '',
            'name': matchedProduct?.name ?? 'Unknown Product',
            'turkishName': matchedProduct?.turkishName ?? 'Bilinmeyen Ürün',
            'stockQuantity': data['stockQuantity'] ?? 0,
            'storeId': store.id,
            'storeName': store.name,
          });
        }
      }
    } catch (e) {
      TelemetryService.logWarning('StoreRepository', 'Şube stok çakışması sorgulama hatası: $e');
    }

    return conflicts;
  }

  @override
  Future<void> saveStore(Store store) async {
    await LocalStorageEngine.putStore(store);
    try {
      await _storesCollection.doc(store.id).set(store.toMap());
      TelemetryService.logInfo('StoreRepository', 'Şube kaydedildi: ${store.name}');
    } catch (e) {
      TelemetryService.logError('StoreRepository', 'Şube Firestore\'a kaydedilemedi', error: e);
    }
  }
}
