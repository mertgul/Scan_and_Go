import 'dart:math';
import 'package:flutter/material.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/receipt.dart';
import '../models/store.dart';
import '../services/database_service.dart';
import '../services/checkout_service.dart';

class CartProvider with ChangeNotifier {
  final List<CartItem> _items = [];
  double _discountPercent = 0.0;
  String? _appliedPromoCode;
  DateTime? _cartStartTime;
  
  Store? _activeStore;
  bool _isCatalogMode = false;
  bool _isInventoryLoading = false;
  Map<String, Map<String, dynamic>> _activeStoreInventory = {};

  List<CartItem> get items => List.unmodifiable(_items);
  double get discountPercent => _discountPercent;
  String? get appliedPromoCode => _appliedPromoCode;
  
  Store? get activeStore => _activeStore;
  bool get isCatalogMode => _isCatalogMode;
  bool get isInventoryLoading => _isInventoryLoading;
  Map<String, Map<String, dynamic>> get activeStoreInventory => _activeStoreInventory;
  DateTime? get cartStartTime => _cartStartTime;

  double get targetSave20 => 150.0;
  double get targetFreeGift => 200.0;

  bool get isSave20Unlocked => subtotal >= targetSave20;
  bool get isFreeGiftUnlocked => subtotal >= targetFreeGift;

  double get amountNeededForSave20 => max(0.0, targetSave20 - subtotal);
  double get amountNeededForFreeGift => max(0.0, targetFreeGift - subtotal);

  int get totalItems => _items.fold(0, (sum, item) => sum + item.quantity);
  double get subtotal => _items.fold(0.0, (sum, item) => sum + item.totalOriginalPrice);
  double get productSavings => _items.fold(0.0, (sum, item) => sum + item.totalSavings);

  double get promoSavings {
    final priceAfterProductDiscounts = subtotal - productSavings;
    return priceAfterProductDiscounts * _discountPercent;
  }

  double get totalSavings => productSavings + promoSavings;
  double get tax => max(0.0, (subtotal - totalSavings) * 0.10);
  double get total => max(0.0, (subtotal - totalSavings) + tax);

  Future<void> setActiveStore(Store? store, {required bool isCatalogMode}) async {
    _activeStore = store;
    _isCatalogMode = isCatalogMode;
    _activeStoreInventory = {};
    _isInventoryLoading = store != null;
    clearCart();
    if (store != null) {
      try {
        final inventory = await DatabaseService.getStoreInventory(store.id);
        if (_activeStore?.id == store.id) {
          _activeStoreInventory = inventory;
        }
      } finally {
        if (_activeStore?.id == store.id) {
          _isInventoryLoading = false;
          notifyListeners();
        }
      }
    }
  }

  bool isProductInStore(Product globalProduct) {
    if (_isCatalogMode) return true;
    if (_activeStore == null) return true;
    if (_isInventoryLoading) return false;
    if (_activeStoreInventory.isEmpty) return true;
    return _activeStoreInventory.containsKey(globalProduct.id);
  }

  Product getStoreProduct(Product globalProduct) {
    if (_activeStore == null) return globalProduct;
    if (_activeStoreInventory.isEmpty) return globalProduct;
    final details = _activeStoreInventory[globalProduct.id];
    if (details == null) return globalProduct;
    
    return Product(
      id: globalProduct.id,
      barcode: globalProduct.barcode,
      name: globalProduct.name,
      turkishName: globalProduct.turkishName,
      description: globalProduct.description,
      turkishDescription: globalProduct.turkishDescription,
      price: (details['price'] as num?)?.toDouble() ?? globalProduct.price,
      costPrice: (details['costPrice'] as num?)?.toDouble() ?? globalProduct.costPrice,
      discountPrice: details['discountPrice'] != null ? (details['discountPrice'] as num).toDouble() : globalProduct.discountPrice,
      imageUrl: globalProduct.imageUrl,
      category: globalProduct.category,
      turkishCategory: details['turkishAisle'] != null && (details['turkishAisle'] as String).isNotEmpty
          ? '${globalProduct.turkishCategory} (${details['turkishAisle']})'
          : globalProduct.turkishCategory,
      stockQuantity: (details['stockQuantity'] as num?)?.toInt() ?? globalProduct.stockQuantity,
      aisleX: details['aisleX'] != null ? (details['aisleX'] as num).toInt() : globalProduct.aisleX,
      aisleY: details['aisleY'] != null ? (details['aisleY'] as num).toInt() : globalProduct.aisleY,
    );
  }

  bool addItem(Product product) {
    if (_isCatalogMode) return false;
    final storeProduct = getStoreProduct(product);

    if (_items.isEmpty) {
      _cartStartTime = DateTime.now();
    }

    final index = _items.indexWhere((item) => item.product.id == storeProduct.id);
    final currentQty = index >= 0 ? _items[index].quantity : 0;
    if (currentQty + 1 > storeProduct.stockQuantity) {
      return false;
    }
    if (index >= 0) {
      _items[index].quantity++;
    } else {
      _items.add(CartItem(product: storeProduct, quantity: 1));
    }
    notifyListeners();
    return true;
  }

  bool addProductWithQuantity(Product product, int quantity) {
    if (_isCatalogMode) return false;
    if (quantity <= 0) return false;
    final storeProduct = getStoreProduct(product);

    if (quantity > storeProduct.stockQuantity) {
      return false;
    }

    if (_items.isEmpty) {
      _cartStartTime = DateTime.now();
    }

    final index = _items.indexWhere((item) => item.product.id == storeProduct.id);
    if (index >= 0) {
      final currentQty = _items[index].quantity;
      if (currentQty + quantity > storeProduct.stockQuantity) {
        return false;
      }
      _items[index].quantity += quantity;
    } else {
      _items.add(CartItem(product: storeProduct, quantity: quantity));
    }
    notifyListeners();
    return true;
  }

  void removeItem(Product product) {
    _items.removeWhere((item) => item.product.id == product.id);
    if (_items.isEmpty) {
      _cartStartTime = null;
    }
    notifyListeners();
  }

  void decrementItem(Product product) {
    final index = _items.indexWhere((item) => item.product.id == product.id);
    if (index >= 0) {
      if (_items[index].quantity > 1) {
        _items[index].quantity--;
      } else {
        _items.removeAt(index);
      }
      if (_items.isEmpty) {
        _cartStartTime = null;
      }
      notifyListeners();
    }
  }

  bool updateQuantity(Product product, int quantity) {
    if (_isCatalogMode) return false;
    final storeProduct = getStoreProduct(product);
    if (quantity > storeProduct.stockQuantity) {
      return false;
    }
    final index = _items.indexWhere((item) => item.product.id == storeProduct.id);
    if (index >= 0) {
      if (quantity <= 0) {
        _items.removeAt(index);
      } else {
        _items[index].quantity = quantity;
      }
      if (_items.isEmpty) {
        _cartStartTime = null;
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  void clearCart() {
    _items.clear();
    _discountPercent = 0.0;
    _appliedPromoCode = null;
    _cartStartTime = null;
    notifyListeners();
  }

  bool applyPromoCode(String code) {
    final upperCode = code.trim().toUpperCase();
    try {
      final coupon = DatabaseService.coupons.firstWhere(
        (c) => c.code == upperCode && c.isActive,
      );
      _discountPercent = coupon.discountPercent;
      _appliedPromoCode = coupon.code;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void removePromoCode() {
    _discountPercent = 0.0;
    _appliedPromoCode = null;
    notifyListeners();
  }

  Future<Receipt> checkout(String paymentMethod, {double loyaltyDiscount = 0.0, int loyaltyPointsUsed = 0}) async {
    final receipt = await CheckoutService.performCheckout(
      items: _items,
      subtotal: subtotal,
      totalSavings: totalSavings,
      tax: tax,
      total: total,
      totalItems: totalItems,
      isFreeGiftUnlocked: isFreeGiftUnlocked,
      cartStartTime: _cartStartTime,
      activeStore: _activeStore,
      activeStoreInventory: _activeStoreInventory,
      paymentMethod: paymentMethod,
      loyaltyDiscount: loyaltyDiscount,
      loyaltyPointsUsed: loyaltyPointsUsed,
      promoDiscountPercent: _discountPercent,
      promoCode: _appliedPromoCode,
    );
    clearCart();
    return receipt;
  }
}
