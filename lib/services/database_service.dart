import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import '../models/coupon.dart';
import '../models/store.dart';
import '../core/di/repository_locator.dart';
import '../core/logging/telemetry_service.dart';
import '../data/datasources/local/local_storage_engine.dart';
import 'weighing_barcode_parser.dart';

/// Clean Architecture Facade Servisi.
/// Tüm veri erişimini ve mutasyonlarını arka planda Repository katmanına (`IProductRepository`, `ICouponRepository`, `IStoreRepository`)
/// delege ederek UI ve Provider katmanlarına geriye dönük tam uyumlu, temiz ve yüksek performanslı bir arayüz sunar.
class DatabaseService {
  // Katalog yalnızca gerçek veriden (Firestore / yerel önbellek) beslenir.
  // Mock ürünler otomatik olarak yüklenmez.
  static List<Product> _products = <Product>[];
  static List<Coupon> _coupons = [
    Coupon(code: 'SAVE10', discountPercent: 0.10),
    Coupon(code: 'SAVE20', discountPercent: 0.20),
  ];
  static List<Store> _stores = [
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

  static List<Product> get products => _products;
  static List<Coupon> get coupons => _coupons;
  static List<Store> get stores => _stores;

  /// Ürün listesini günceller. Boş liste de geçerli bir sonuçtur:
  /// katalogda gerçekten ürün yoksa arayüz boş durum göstermelidir.
  static void refreshProducts(List<Product> products) {
    _products = List<Product>.from(products);
  }

  /// Oturum açıldıktan sonra kataloğu sunucudan zorla tazeler.
  /// Firestore kuralları kimlik doğrulaması istediğinde ilk yükleme
  /// başarısız olabildiği için giriş sonrası çağrılır.
  static Future<void> refreshCatalog() async {
    try {
      final products = await RepositoryLocator.productRepository.getProducts(forceRefresh: true);
      _products = List<Product>.from(products);
    } catch (e) {
      TelemetryService.logWarning('DatabaseService', 'Katalog tazelenemedi: $e');
    }
  }

  /// Veritabanı ve yerel önbellek katmanını başlatır
  static Future<void> init() async {
    try {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {}

    try {
      // 1. Ürünleri repository üzerinden yükle (boş sonuç da geçerlidir)
      final prods = await RepositoryLocator.productRepository.getProducts();
      _products = List<Product>.from(prods);

      // 2. Kuponları repository üzerinden yükle
      final coups = await RepositoryLocator.couponRepository.getCoupons();
      if (coups.isNotEmpty) {
        _coupons = coups;
      }

      // 3. Şubeleri repository üzerinden yükle
      final strs = await RepositoryLocator.storeRepository.getStores();
      if (strs.isNotEmpty) {
        _stores = strs;
      }

      TelemetryService.logInfo('DatabaseService', 'DatabaseService repository katmanı üzerinden başarıyla başlatıldı.');
    } catch (e) {
      TelemetryService.logError('DatabaseService', 'Veritabanı başlatılırken hata oluştu', error: e);
      final localProds = LocalStorageEngine.getAllProducts();
      _products = List<Product>.from(localProds);
      final localCoups = LocalStorageEngine.getAllCoupons();
      _coupons = localCoups.isNotEmpty ? localCoups : _coupons;
      final localStores = LocalStorageEngine.getAllStores();
      _stores = localStores.isNotEmpty ? localStores : _stores;
    }
  }

  /// Barkoda veya terazi gramajına göre tek bir ürünü ayrıştırarak bulur
  static Product? getProductByBarcode(String barcode) {
    try {
      final exactMatch = _products.firstWhere((p) => p.barcode == barcode);
      return exactMatch;
    } catch (_) {
      if (WeighingBarcodeParser.isWeighingBarcode(barcode)) {
        final parsed = WeighingBarcodeParser.parse(barcode, availableProducts: _products);
        if (parsed != null) {
          return parsed.product;
        }
      }
      return null;
    }
  }

  /// Ürün adına veya kategorisine göre arama yapar
  static List<Product> searchProducts(String query, bool isTurkish) {
    if (query.isEmpty) return [];
    final lowerQuery = query.toLowerCase();
    return _products.where((p) {
      final name = isTurkish ? p.turkishName : p.name;
      final category = isTurkish ? p.turkishCategory : p.category;
      return name.toLowerCase().contains(lowerQuery) ||
          category.toLowerCase().contains(lowerQuery) ||
          p.barcode.contains(lowerQuery);
    }).toList();
  }

  /// İndirimli ürünleri listeler
  static List<Product> getDiscountedProducts() {
    return _products.where((p) => p.hasDiscount).toList();
  }

  /// Yeni ürün ekler (Repository üzerinden)
  static Future<void> addProduct(Product product) async {
    await RepositoryLocator.productRepository.addProduct(product);
    _products.removeWhere((p) => p.id == product.id);
    _products.add(product);
  }

  /// Ürünü günceller (Repository üzerinden)
  static Future<void> updateProduct(Product product) async {
    await RepositoryLocator.productRepository.updateProduct(product);
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index >= 0) {
      _products[index] = product;
    } else {
      _products.add(product);
    }
  }

  /// Ürünü siler (Repository üzerinden)
  static Future<void> deleteProduct(String id) async {
    await RepositoryLocator.productRepository.deleteProduct(id);
    _products.removeWhere((p) => p.id == id);
  }

  /// Kupon ekler (Repository üzerinden)
  static Future<void> addCoupon(Coupon coupon) async {
    await RepositoryLocator.couponRepository.addCoupon(coupon);
    _coupons.removeWhere((c) => c.code == coupon.code);
    _coupons.add(coupon);
  }

  /// Kuponu siler (Repository üzerinden)
  static Future<void> deleteCoupon(String code) async {
    await RepositoryLocator.couponRepository.deleteCoupon(code);
    _coupons.removeWhere((c) => c.code == code);
  }

  /// Sistemde kayıtlı şubeleri getirir
  static Future<List<Store>> getStores() async {
    final list = await RepositoryLocator.storeRepository.getStores();
    _stores = list;
    return list;
  }

  /// Şube envanterini getirir
  static Future<Map<String, Map<String, dynamic>>> getStoreInventory(String storeId) async {
    return await RepositoryLocator.storeRepository.getStoreInventory(storeId);
  }

  /// Şubedeki ürün stoğunu günceller
  static Future<void> updateStoreInventoryStock(String storeId, String productId, int newStock) async {
    await RepositoryLocator.storeRepository.updateStoreInventoryStock(storeId, productId, newStock);
  }

  /// Stok çakışmalarını listeler
  static Future<List<Map<String, dynamic>>> getStockConflicts() async {
    return await RepositoryLocator.storeRepository.getStockConflicts(_products);
  }
}
