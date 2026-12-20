import '../../models/store.dart';
import '../../models/product.dart';

/// Şube ve mağaza içi envanter yönetimi için Domain katmanı soyut kontratı (Clean Architecture)
abstract class IStoreRepository {
  /// Sistemde kayıtlı mağaza şubelerini getirir (önce yerel önbellek, sonra sunucu).
  Future<List<Store>> getStores({bool forceRefresh = false});

  /// Belirli bir şubeye ait anlık stok ve fiyat envanterini getirir.
  Future<Map<String, Map<String, dynamic>>> getStoreInventory(String storeId);

  /// Şubedeki ürün stoğunu günceller.
  Future<void> updateStoreInventoryStock(String storeId, String productId, int newStock);

  /// Stok çakışmalarını ve negatif/kritik envanter durumlarını listeler.
  Future<List<Map<String, dynamic>>> getStockConflicts(List<Product> products);

  /// Yeni şube ekler veya günceller.
  Future<void> saveStore(Store store);
}
