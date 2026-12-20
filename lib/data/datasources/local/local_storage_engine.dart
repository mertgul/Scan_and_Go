import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/logging/telemetry_service.dart';
import '../../../services/secure_storage_service.dart';
import '../../../models/product.dart';
import '../../../models/receipt.dart';
import '../../../models/coupon.dart';
import '../../../models/store.dart';

/// Yüksek performanslı, O(1) indeksli ve asenkron kalıcı yerel veri önbellek motoru.
/// SharedPreferences disk I/O darboğazlarını engellemek için RAM içi indeksleme kullanır.
class LocalStorageEngine {
  static const String _keyProducts = 'scan_go_v2_products_cache';
  static const String _keyReceipts = 'scan_go_v2_receipts_cache';
  static const String _keySecureReceipts = 'sag_secure_receipts_cache_v2';
  static const String _keyCoupons = 'scan_go_v2_coupons_cache';
  static const String _keyStores = 'scan_go_v2_stores_cache';

  // RAM İçi İndeksler (O(1) anlık erişim)
  static final Map<String, Product> _productsById = {};
  static final Map<String, Product> _productsByBarcode = {};
  static final Map<String, Product> _productsByPlu = {};
  static final List<Receipt> _receiptsCache = [];
  static final Map<String, Coupon> _couponsByCode = {};
  static final Map<String, Store> _storesById = {};

  static bool _isLoaded = false;

  /// Önbellek motorunu başlatır ve diskteki verileri RAM indekslerine yükler.
  static Future<void> initialize() async {
    if (_isLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Ürünleri yükle ve indeksle
      final productsJson = prefs.getStringList(_keyProducts);
      if (productsJson != null && productsJson.isNotEmpty) {
        _productsById.clear();
        _productsByBarcode.clear();
        _productsByPlu.clear();

        for (var str in productsJson) {
          final prod = Product.fromJson(jsonDecode(str));
          _indexProduct(prod);
        }
        TelemetryService.logInfo('LocalStorageEngine', '${_productsById.length} ürün RAM indeksine yüklendi.');
      }

      // Fişleri şifreli depodan yükle; varsa eski şifresiz SharedPreferences önbelleğini taşı ve temizle
      _receiptsCache.clear();
      final secureData = await SecureStorageService.readJson(_keySecureReceipts);
      final secureList = secureData?['receipts'];
      if (secureList is List) {
        for (var item in secureList) {
          if (item is Map<String, dynamic>) {
            _receiptsCache.add(Receipt.fromJson(item));
          } else if (item is Map) {
            _receiptsCache.add(Receipt.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }

      final legacyReceiptsJson = prefs.getStringList(_keyReceipts);
      if (legacyReceiptsJson != null) {
        if (_receiptsCache.isEmpty && legacyReceiptsJson.isNotEmpty) {
          for (var str in legacyReceiptsJson) {
            _receiptsCache.add(Receipt.fromJson(jsonDecode(str)));
          }
          await _persistReceiptsEncrypted();
        }
        await prefs.remove(_keyReceipts);
      }

      if (_receiptsCache.isNotEmpty) {
        TelemetryService.logInfo('LocalStorageEngine', '${_receiptsCache.length} fiş şifreli önbellekten RAM\'e yüklendi.');
      }

      // Kuponları yükle
      final couponsJson = prefs.getStringList(_keyCoupons);
      if (couponsJson != null && couponsJson.isNotEmpty) {
        _couponsByCode.clear();
        for (var str in couponsJson) {
          final coupon = Coupon.fromJson(jsonDecode(str));
          _couponsByCode[coupon.code.toUpperCase()] = coupon;
        }
        TelemetryService.logInfo('LocalStorageEngine', '${_couponsByCode.length} kupon RAM indeksine yüklendi.');
      }

      // Şubeleri yükle
      final storesJson = prefs.getStringList(_keyStores);
      if (storesJson != null && storesJson.isNotEmpty) {
        _storesById.clear();
        for (var str in storesJson) {
          final store = Store.fromMap(jsonDecode(str));
          _storesById[store.id] = store;
        }
        TelemetryService.logInfo('LocalStorageEngine', '${_storesById.length} şube RAM indeksine yüklendi.');
      }

      _isLoaded = true;
    } catch (e, stack) {
      TelemetryService.logError('LocalStorageEngine', 'Önbellek başlatılırken hata oluştu', error: e, stackTrace: stack);
    }
  }

  static void _indexProduct(Product product) {
    _productsById[product.id] = product;
    _productsByBarcode[product.barcode] = product;
    if (product.itemPluCode != null && product.itemPluCode!.isNotEmpty) {
      _productsByPlu[product.itemPluCode!] = product;
    }
  }

  // --- Ürün Operasyonları ---

  static List<Product> getAllProducts() {
    return List.unmodifiable(_productsById.values.toList());
  }

  static Product? getProductById(String id) {
    return _productsById[id];
  }

  static Product? getProductByBarcode(String barcode) {
    return _productsByBarcode[barcode];
  }

  static Product? getProductByPlu(String plu) {
    return _productsByPlu[plu];
  }

  static Future<void> saveProducts(List<Product> products) async {
    _productsById.clear();
    _productsByBarcode.clear();
    _productsByPlu.clear();

    for (var prod in products) {
      _indexProduct(prod);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = products.map((p) => jsonEncode(p.toJson())).toList();
      await prefs.setStringList(_keyProducts, jsonList);
      TelemetryService.logDebug('LocalStorageEngine', '${products.length} ürün diske yazıldı.');
    } catch (e) {
      TelemetryService.logWarning('LocalStorageEngine', 'Ürünler diske kaydedilemedi: $e');
    }
  }

  static Future<void> putProduct(Product product) async {
    _indexProduct(product);
    await saveProducts(_productsById.values.toList());
  }

  static Future<void> removeProduct(String id) async {
    final prod = _productsById.remove(id);
    if (prod != null) {
      _productsByBarcode.remove(prod.barcode);
      if (prod.itemPluCode != null) _productsByPlu.remove(prod.itemPluCode);
      await saveProducts(_productsById.values.toList());
    }
  }

  // --- Fiş Operasyonları ---

  static List<Receipt> getReceipts({String? userId}) {
    if (userId != null) {
      return _receiptsCache.where((r) => r.userId == userId).toList();
    }
    return List.unmodifiable(_receiptsCache);
  }

  static Future<void> _persistReceiptsEncrypted() async {
    await SecureStorageService.writeJson(_keySecureReceipts, {
      'receipts': _receiptsCache.map((r) => r.toJson()).toList(),
    });
  }

  static Future<void> saveReceipt(Receipt receipt) async {
    _receiptsCache.removeWhere((r) => r.id == receipt.id);
    _receiptsCache.insert(0, receipt);

    try {
      await _persistReceiptsEncrypted();
    } catch (e) {
      TelemetryService.logWarning('LocalStorageEngine', 'Fiş şifreli depoya kaydedilemedi: $e');
    }
  }

  static Future<void> clearUserReceipts(String userId) async {
    _receiptsCache.removeWhere((r) => r.userId == userId);
    try {
      await _persistReceiptsEncrypted();
      TelemetryService.logInfo('LocalStorageEngine', 'Kullanıcı $userId yerel fiş önbelleği temizlendi.');
    } catch (e) {
      TelemetryService.logWarning('LocalStorageEngine', 'Fiş temizleme şifreli depoya yansıtılamadı: $e');
    }
  }

  // --- Kupon Operasyonları ---

  static List<Coupon> getAllCoupons() {
    return List.unmodifiable(_couponsByCode.values.toList());
  }

  static Coupon? getCouponByCode(String code) {
    return _couponsByCode[code.toUpperCase().trim()];
  }

  static Future<void> saveCoupons(List<Coupon> coupons) async {
    _couponsByCode.clear();
    for (var c in coupons) {
      _couponsByCode[c.code.toUpperCase()] = c;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = coupons.map((c) => jsonEncode(c.toJson())).toList();
      await prefs.setStringList(_keyCoupons, jsonList);
    } catch (e) {
      TelemetryService.logWarning('LocalStorageEngine', 'Kuponlar diske kaydedilemedi: $e');
    }
  }

  static Future<void> putCoupon(Coupon coupon) async {
    _couponsByCode[coupon.code.toUpperCase()] = coupon;
    await saveCoupons(_couponsByCode.values.toList());
  }

  static Future<void> removeCoupon(String code) async {
    final removed = _couponsByCode.remove(code.toUpperCase().trim());
    if (removed != null) {
      await saveCoupons(_couponsByCode.values.toList());
    }
  }

  // --- Şube Operasyonları ---

  static List<Store> getAllStores() {
    return List.unmodifiable(_storesById.values.toList());
  }

  static Store? getStoreById(String id) {
    return _storesById[id];
  }

  static Future<void> saveStores(List<Store> stores) async {
    _storesById.clear();
    for (var s in stores) {
      _storesById[s.id] = s;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = stores.map((s) => jsonEncode(s.toMap())).toList();
      await prefs.setStringList(_keyStores, jsonList);
    } catch (e) {
      TelemetryService.logWarning('LocalStorageEngine', 'Şubeler diske kaydedilemedi: $e');
    }
  }

  static Future<void> putStore(Store store) async {
    _storesById[store.id] = store;
    await saveStores(_storesById.values.toList());
  }

  // --- Fuzzy Ürün Arama (O-1 — SQLite FTS5 eşdeğeri RAM içi bulanık arama) ---

  /// Yazım hatalarına toleranslı, Türkçe karakterlere duyarlı anlık ürün arama.
  /// Hem İngilizce hem Türkçe ürün adlarında ve barkod eşleşmelerinde çalışır.
  /// Büyük kataloglarda (<10ms) RAM içi indeks üzerinden sonuç döner.
  static List<Product> fuzzySearchProducts(String query, {int maxResults = 30}) {
    if (query.trim().isEmpty) return [];
    final normalizedQuery = _normalizeForSearch(query.trim().toLowerCase());
    final queryWords = normalizedQuery.split(RegExp(r'\s+'));

    final scored = <_ScoredProduct>[];

    for (final product in _productsById.values) {
      final nameEn = _normalizeForSearch(product.name.toLowerCase());
      final nameTr = _normalizeForSearch(product.turkishName.toLowerCase());
      final barcode = product.barcode.toLowerCase();
      final category = _normalizeForSearch(product.category.toLowerCase());

      int score = 0;

      // Barkod tam eşleşme: en yüksek öncelik
      if (barcode == normalizedQuery || barcode.startsWith(normalizedQuery)) {
        score += 200;
      }

      // Başlangıç eşleşmesi
      if (nameTr.startsWith(normalizedQuery) || nameEn.startsWith(normalizedQuery)) {
        score += 100;
      }

      // Tam alt dize eşleşmesi
      if (nameTr.contains(normalizedQuery) || nameEn.contains(normalizedQuery)) {
        score += 60;
      }

      // Kelime bazlı eşleşme (birden fazla kelimeli sorgular için)
      for (final word in queryWords) {
        if (word.length < 2) continue;
        if (nameTr.contains(word)) score += 20;
        if (nameEn.contains(word)) score += 15;
        if (category.contains(word)) score += 5;
      }

      // Levenshtein tabanlı yakınlık (kısa sorgu / yazım hatası toleransı)
      if (score == 0 && normalizedQuery.length >= 3) {
        final distTr = _levenshteinDistance(normalizedQuery, nameTr.substring(0, nameTr.length.clamp(0, normalizedQuery.length + 3)));
        final distEn = _levenshteinDistance(normalizedQuery, nameEn.substring(0, nameEn.length.clamp(0, normalizedQuery.length + 3)));
        final minDist = distTr < distEn ? distTr : distEn;
        if (minDist <= 2) score += (3 - minDist) * 8;
      }

      if (score > 0) {
        scored.add(_ScoredProduct(product: product, score: score));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(maxResults).map((s) => s.product).toList();
  }

  /// Türkçe karakterleri ASCII'ye normalize eder (fuzzy arama için)
  static String _normalizeForSearch(String input) {
    return input
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'i')
        .replaceAll('ğ', 'g')
        .replaceAll('Ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('Ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('Ş', 's')
        .replaceAll('ö', 'o')
        .replaceAll('Ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll('Ç', 'c');
  }

  /// Klasik Levenshtein Mesafesi (Düzenleme Uzaklığı) hesaplama
  static int _levenshteinDistance(String s, String t) {
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;
    final d = List.generate(s.length + 1, (i) => List.generate(t.length + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)));
    for (int i = 1; i <= s.length; i++) {
      for (int j = 1; j <= t.length; j++) {
        if (s[i - 1] == t[j - 1]) {
          d[i][j] = d[i - 1][j - 1];
        } else {
          d[i][j] = 1 + [d[i - 1][j], d[i][j - 1], d[i - 1][j - 1]].reduce((a, b) => a < b ? a : b);
        }
      }
    }
    return d[s.length][t.length];
  }

  /// Önbellek sıfırlama (Test ve logout için)
  static void clearAll() {
    _productsById.clear();
    _productsByBarcode.clear();
    _productsByPlu.clear();
    _receiptsCache.clear();
    _couponsByCode.clear();
    _storesById.clear();
    _isLoaded = false;
  }
}

/// Fuzzy arama iç yardımcı sınıfı
class _ScoredProduct {
  final Product product;
  final int score;
  const _ScoredProduct({required this.product, required this.score});
}
