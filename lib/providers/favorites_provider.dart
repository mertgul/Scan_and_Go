import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../services/database_service.dart';

/// Kullanıcının favori ürünlerini cihazda tutan sağlayıcı.
///
/// `ShoppingListProvider` ile aynı kalıcılık desenini kullanır: ürünler barkod
/// ile saklanır, görüntülenirken güncel katalogdan çözülür.
class FavoritesProvider with ChangeNotifier {
  static const String _storageKey = 'saved_favorites_v1';

  final List<String> _barcodes = [];
  bool _isLoaded = false;

  FavoritesProvider() {
    _loadFromStorage();
  }

  List<String> get barcodes => List.unmodifiable(_barcodes);

  bool get isLoaded => _isLoaded;

  bool get isEmpty => _barcodes.isEmpty;

  int get count => _barcodes.length;

  /// Katalogda bulunabilen favori ürünler.
  List<Product> get products {
    final result = <Product>[];
    for (final barcode in _barcodes) {
      final product = DatabaseService.getProductByBarcode(barcode);
      if (product != null) result.add(product);
    }
    return result;
  }

  bool isFavorite(String barcode) => _barcodes.contains(barcode);

  /// Favori durumunu değiştirir ve yeni durumu döndürür.
  Future<bool> toggle(Product product) async {
    final isNowFavorite = !_barcodes.contains(product.barcode);
    if (isNowFavorite) {
      _barcodes.add(product.barcode);
    } else {
      _barcodes.remove(product.barcode);
    }
    notifyListeners();
    await _saveToStorage();
    return isNowFavorite;
  }

  /// QR / metin ile gelen barkodları ekler. Eklenen yeni barkod sayısını döndürür.
  Future<int> importBarcodes(Iterable<String> barcodes) async {
    var added = 0;
    for (final raw in barcodes) {
      final barcode = raw.trim();
      if (barcode.isEmpty || _barcodes.contains(barcode)) continue;
      _barcodes.add(barcode);
      added++;
      if (_barcodes.length >= 500) break;
    }

    if (added > 0) {
      notifyListeners();
      await _saveToStorage();
    }
    return added;
  }

  Future<void> removeBarcode(String barcode) async {
    if (_barcodes.remove(barcode)) {
      notifyListeners();
      await _saveToStorage();
    }
  }

  Future<void> clear() async {
    if (_barcodes.isEmpty) return;
    _barcodes.clear();
    notifyListeners();
    await _saveToStorage();
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _barcodes
            ..clear()
            ..addAll(decoded.map((value) => value.toString()).where((value) => value.isNotEmpty));
        }
      }
    } catch (e) {
      debugPrint('[FavoritesProvider] Yükleme hatası: $e');
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_barcodes));
    } catch (e) {
      debugPrint('[FavoritesProvider] Kaydetme hatası: $e');
    }
  }
}
