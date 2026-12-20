import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_product_repository.dart';
import '../../models/product.dart';
import '../../services/database_service.dart';
import '../../services/weighing_barcode_parser.dart';
import '../datasources/local/local_storage_engine.dart';

/// Eski sürümlerde yerel önbelleğe yazılan mock ürünlerin kimlik/barkod
/// imzaları.
///
/// Bu ürünler hiçbir zaman Firestore kataloğuna ait değildi; uygulama
/// çevrimdışıyken varsayılan veri olarak gösteriliyordu. Artık katalog
/// yalnızca gerçek (Firestore) veriden beslenir. Yalnızca hem kimlik hem
/// barkod eşleştiğinde temizlik yapılır; böylece aynı kimliği kullanan
/// gerçek bir ürün yanlışlıkla silinmez.
const Map<String, String> _legacyMockProductSignatures = {
  '1': '8690637504625',
  '2': '8690504113002',
  '3': '8690576001009',
  '4': '8690526084021',
  '5': '8691707000128',
  '6': '8690123456789',
  '7': '8690624103817',
  '8': '8680131410214',
  '9': '8690533008912',
  '10': '8693006101131',
  '11': '8690757001233',
  '12': '8690504033324',
  '13': '8690637123451',
  '14': '8690515152342',
  '15': '8690504033325',
  'apple': '2700001000003',
  'tomato': '2700002000000',
  'cucumber': '2700003000007',
  'banana': '2700004000004',
};

bool _isLegacyMockProduct(Product product) =>
    _legacyMockProductSignatures[product.id] == product.barcode;

/// Clean Architecture uyumlu ProductRepository implementasyonu.
/// Çevrimdışı öncelikli (Offline-First) ve RAM indeksli çalışır.
class ProductRepositoryImpl implements IProductRepository {
  final FirebaseFirestore? _firestoreInstance;

  ProductRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _productsCollection => _firestore.collection('products');

  @override
  Future<List<Product>> getProducts({bool forceRefresh = false}) async {
    // 1. Yerel önbellek (eski mock kayıtları ayıklanmış)
    final cached = await _loadSanitizedCache();

    if (cached.isNotEmpty && !forceRefresh) {
      // Arka planda sunucudan sessizce senkronize et
      _syncWithServer();
      DatabaseService.refreshProducts(cached);
      return cached;
    }

    try {
      final snapshot = await _productsCollection
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 5));
      final products = _mapDocuments(snapshot.docs);
      await LocalStorageEngine.saveProducts(products);
      DatabaseService.refreshProducts(products);
      return products;
    } catch (e) {
      TelemetryService.logWarning('ProductRepository', 'Sunucudan ürün çekilemedi: $e');
    }

    // Sunucuya ulaşılamadıysa son geçerli yerel önbellek kullanılır.
    // Varsayılan/mock ürünler artık hiçbir ortamda otomatik yüklenmez.
    DatabaseService.refreshProducts(cached);
    return cached;
  }

  /// Yerel önbelleği okur ve eski mock kayıtlarını kalıcı olarak temizler.
  Future<List<Product>> _loadSanitizedCache() async {
    final raw = LocalStorageEngine.getAllProducts();
    if (raw.isEmpty) return const [];

    final sanitized = raw.where((p) => !_isLegacyMockProduct(p)).toList();
    if (sanitized.length != raw.length) {
      await LocalStorageEngine.saveProducts(sanitized);
      TelemetryService.logInfo(
        'ProductRepository',
        '${raw.length - sanitized.length} eski mock ürün önbellekten temizlendi.',
      );
    }
    return sanitized;
  }

  List<Product> _mapDocuments(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final products = <Product>[];
    for (final doc in docs) {
      try {
        products.add(Product.fromJson(doc.data(), fallbackId: doc.id));
      } catch (e) {
        // Tek bir bozuk doküman tüm kataloğu düşürmesin.
        TelemetryService.logWarning('ProductRepository', 'Ürün dokümanı okunamadı (${doc.id}): $e');
      }
    }
    return products;
  }

  Future<void> _syncWithServer() async {
    try {
      final snapshot = await _productsCollection
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      final serverProducts = _mapDocuments(snapshot.docs);
      await LocalStorageEngine.saveProducts(serverProducts);
      DatabaseService.refreshProducts(serverProducts);
      TelemetryService.logDebug(
        'ProductRepository',
        '${serverProducts.length} ürün sunucuyla senkronize edildi.',
      );
    } catch (_) {}
  }

  @override
  Future<Product?> getProductByBarcode(String barcode) async {
    // 1. Doğrudan barkod eşleşmesi (O(1))
    final exactMatch = LocalStorageEngine.getProductByBarcode(barcode);
    if (exactMatch != null) return exactMatch;

    // 2. GS1 / EAN-13 Terazi barkodu ayrıştırma (20-29 önekleri)
    if (WeighingBarcodeParser.isWeighingBarcode(barcode)) {
      final allProducts = LocalStorageEngine.getAllProducts();
      final parsed = WeighingBarcodeParser.parse(barcode, availableProducts: allProducts);
      if (parsed != null) {
        TelemetryService.logAnalytics('WeighingBarcodeScanned', parameters: {
          'barcode': barcode,
          'product': parsed.product.name,
          'weightGrams': parsed.weightGrams,
          'price': parsed.calculatedPrice,
        });
        return parsed.product;
      }
    }

    return null;
  }

  @override
  Future<List<Product>> searchProducts(String query, {required bool isTurkish}) async {
    if (query.isEmpty) return [];
    final lowerQuery = query.toLowerCase();
    final all = LocalStorageEngine.getAllProducts();

    return all.where((p) {
      final name = isTurkish ? p.turkishName : p.name;
      final category = isTurkish ? p.turkishCategory : p.category;
      return name.toLowerCase().contains(lowerQuery) ||
          category.toLowerCase().contains(lowerQuery) ||
          p.barcode.contains(lowerQuery);
    }).toList();
  }

  @override
  Future<List<Product>> getDiscountedProducts() async {
    final all = LocalStorageEngine.getAllProducts();
    return all.where((p) => p.hasDiscount).toList();
  }

  @override
  Future<void> addProduct(Product product) async {
    await LocalStorageEngine.putProduct(product);
    try {
      await _productsCollection.doc(product.id).set(product.toJson());
      TelemetryService.logInfo('ProductRepository', 'Ürün eklendi: ${product.name}');
    } catch (e) {
      TelemetryService.logError('ProductRepository', 'Ürün Firestore\'a eklenemedi', error: e);
    }
  }

  @override
  Future<void> updateProduct(Product product) async {
    await LocalStorageEngine.putProduct(product);
    try {
      await _productsCollection.doc(product.id).set(product.toJson());
      TelemetryService.logInfo('ProductRepository', 'Ürün güncellendi: ${product.name}');
    } catch (e) {
      TelemetryService.logError('ProductRepository', 'Ürün Firestore\'da güncellenemedi', error: e);
    }
  }

  @override
  Future<void> deleteProduct(String id) async {
    await LocalStorageEngine.removeProduct(id);
    try {
      await _productsCollection.doc(id).delete();
      TelemetryService.logInfo('ProductRepository', 'Ürün silindi: ID $id');
    } catch (e) {
      TelemetryService.logError('ProductRepository', 'Ürün Firestore\'dan silinemedi', error: e);
    }
  }
}
