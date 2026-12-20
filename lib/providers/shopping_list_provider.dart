import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/shopping_list_item.dart';
import '../models/product.dart';
import '../models/store.dart';
import '../models/cart_item.dart';
import '../services/database_service.dart';
import '../utils/pathfinder.dart';

class ShoppingListProvider with ChangeNotifier {
  static const String _storageKey = 'saved_shopping_list_v1';
  final List<ShoppingListItem> _items = [];
  bool _isLoaded = false;

  List<ShoppingListItem> get items => List.unmodifiable(_items);
  bool get isLoaded => _isLoaded;

  int get totalItems => _items.length;
  int get checkedCount => _items.where((i) => i.isChecked).length;
  int get remainingCount => _items.where((i) => !i.isChecked).length;
  bool get isEmpty => _items.isEmpty;

  double get estimatedTotal => _items.fold(
        0.0,
        (sum, item) => sum + (item.product.effectivePrice * item.quantity),
      );

  double get progress => _items.isEmpty ? 0.0 : checkedCount / totalItems;

  ShoppingListProvider() {
    _loadFromStorage();
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw);
        _items.clear();
        for (var item in decoded) {
          final parsed = ShoppingListItem.fromJson(item, availableProducts: DatabaseService.products);
          if (parsed != null) {
            _items.add(parsed);
          }
        }
      }
    } catch (e) {
      debugPrint('[ShoppingListProvider] Yükleme hatası: $e');
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final listJson = _items.map((i) => i.toJson()).toList();
      await prefs.setString(_storageKey, jsonEncode(listJson));
    } catch (e) {
      debugPrint('[ShoppingListProvider] Kaydetme hatası: $e');
    }
  }

  Future<void> addItem(Product product, {int quantity = 1}) async {
    final existingIdx = _items.indexWhere((i) => i.product.id == product.id);
    if (existingIdx >= 0) {
      _items[existingIdx] = _items[existingIdx].copyWith(
        quantity: _items[existingIdx].quantity + quantity,
      );
    } else {
      _items.add(ShoppingListItem(
        id: product.id,
        product: product,
        quantity: max(1, quantity),
      ));
    }
    notifyListeners();
    await _saveToStorage();
  }

  Future<void> removeItem(String productId) async {
    _items.removeWhere((i) => i.product.id == productId || i.id == productId);
    notifyListeners();
    await _saveToStorage();
  }

  Future<void> updateQuantity(String productId, int quantity) async {
    final idx = _items.indexWhere((i) => i.product.id == productId || i.id == productId);
    if (idx >= 0) {
      if (quantity <= 0) {
        _items.removeAt(idx);
      } else {
        _items[idx] = _items[idx].copyWith(quantity: quantity);
      }
      notifyListeners();
      await _saveToStorage();
    }
  }

  Future<void> toggleChecked(String productId) async {
    final idx = _items.indexWhere((i) => i.product.id == productId || i.id == productId);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(isChecked: !_items[idx].isChecked);
      notifyListeners();
      await _saveToStorage();
    }
  }

  Future<void> clearAll() async {
    _items.clear();
    notifyListeners();
    await _saveToStorage();
  }

  /// Sepete eklenen ürünleri kontrol listesiyle otomatik eşler
  void syncWithCart(List<CartItem> cartItems) {
    bool changed = false;
    final cartBarcodes = cartItems.map((c) => c.product.barcode).toSet();

    for (int i = 0; i < _items.length; i++) {
      if (!_items[i].isChecked && cartBarcodes.contains(_items[i].product.barcode)) {
        _items[i] = _items[i].copyWith(isChecked: true);
        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
      _saveToStorage();
    }
  }

  /// Listenin reyon sıralı en kısa rotasını hesaplar (A* + TSP Gezgin Satıcı)
  ///
  /// [items] verilirse yerel liste yerine bu kalemler kullanılır. Ortak liste
  /// modunda gerçek zamanlı gelen ürünler için kullanılır.
  Map<String, dynamic> calculateOptimizedRoute(
    Store? store, {
    required bool isTurkish,
    List<ShoppingListItem>? items,
  }) {
    final sourceItems = items ?? _items;
    final layout = store?.mapLayout ?? Pathfinder.getDefaultLayout();
    final height = layout.length;
    final width = layout[0].length;

    Point<int> entry = const Point<int>(0, 0);
    Point<int> exit = Point<int>(width - 1, 0);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (layout[y][x] == Pathfinder.entryGate) {
          entry = Point<int>(x, y);
        } else if (layout[y][x] == Pathfinder.exitGate) {
          exit = Point<int>(x, y);
        }
      }
    }

    // Yalnızca henüz alınmamış (unchecked) ürünleri durak olarak ziyaret et
    final uncheckedItems = sourceItems.where((i) => !i.isChecked).toList();
    final Map<Point<int>, List<ShoppingListItem>> pointToItems = {};

    for (var item in uncheckedItems) {
      final p = item.product;
      // Reyon koordinatı tanımlıysa orayı, değilse varsayılan reyon noktasını ata
      final pt = (p.aisleX != null && p.aisleY != null)
          ? Point<int>(p.aisleX!, p.aisleY!)
          : Point<int>((p.id.hashCode.abs() % (width - 2)) + 1, (p.id.hashCode.abs() % (height - 2)) + 1);

      pointToItems.putIfAbsent(pt, () => []).add(item);
    }

    final List<Map<String, dynamic>> itemsToVisit = [];
    pointToItems.forEach((pt, list) {
      final label = list.map((i) => isTurkish ? i.product.turkishName : i.product.name).join(', ');
      final category = isTurkish ? list.first.product.turkishCategory : list.first.product.category;
      itemsToVisit.add({
        'point': pt,
        'label': label,
        'category': category,
        'items': list,
      });
    });

    final routeData = Pathfinder.optimizeRoute(
      grid: layout,
      entry: entry,
      exit: exit,
      itemsToVisit: itemsToVisit,
    );

    final List<Point<int>> finalPath = routeData['path'] ?? [];
    final List<Map<String, dynamic>> orderedStops = List<Map<String, dynamic>>.from(routeData['stops'] ?? []);

    return {
      'layout': layout,
      'entry': entry,
      'exit': exit,
      'path': finalPath,
      'stops': orderedStops,
      'uncheckedItems': uncheckedItems,
      'estimatedDistanceMeters': finalPath.length * 0.8, // Her ızgara adımı ~0.8 metre
    };
  }
}
