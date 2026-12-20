import '../../models/product.dart';

/// Ürün veri erişim ve yönetimi için Domain katmanı soyut kontratı (Clean Architecture)
abstract class IProductRepository {
  /// Tüm ürünleri getirir (Önce yerel indekslenmiş önbellek, ardından sunucu senkronizasyonu).
  Future<List<Product>> getProducts({bool forceRefresh = false});

  /// Barkod veya terazi formatına göre tek bir ürünü ayrıştırarak bulur.
  Future<Product?> getProductByBarcode(String barcode);

  /// Ürün adına veya kategorisine göre yerel arama yapar.
  Future<List<Product>> searchProducts(String query, {required bool isTurkish});

  /// İndirimli ürünleri listeler.
  Future<List<Product>> getDiscountedProducts();

  /// Yeni ürün ekler (yerel önbellek ve sunucuya yazar).
  Future<void> addProduct(Product product);

  /// Ürünü günceller.
  Future<void> updateProduct(Product product);

  /// Ürünü siler.
  Future<void> deleteProduct(String id);
}
