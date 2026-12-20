import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/receipt.dart';
import '../models/product.dart';
import 'secure_storage_service.dart';

class StorageService {
  static const String _keyReceipts = 'scan_and_go_receipts';
  static const String _keySecureReceipts = 'sag_secure_receipts_cache_v1';
  static const String _keyDarkMode = 'scan_and_go_dark_mode';
  static const String _keyLanguage = 'scan_and_go_language';
  static const String _keyProducts = 'scan_and_go_products';
  // NOT: _keyAuthUser, _keyAuthRole ve fis onbellegi SecureStorageService'e tasindi.
  // Hassas veriler artik iOS Keychain / Android sifreli depoda saklanmaktadir.

  static final List<Receipt> _memoryReceiptsFallback = [];

  static final _firestore = FirebaseFirestore.instance;
  static final CollectionReference<Map<String, dynamic>> _receiptsCollection = _firestore.collection('receipts');

  static Future<List<Receipt>> _loadEncryptedReceipts() async {
    try {
      final secureData = await SecureStorageService.readJson(_keySecureReceipts);
      final secureList = secureData?['receipts'];
      if (secureList is List) {
        final loaded = <Receipt>[];
        for (final item in secureList) {
          if (item is Map<String, dynamic>) {
            loaded.add(Receipt.fromJson(item));
          } else if (item is Map) {
            loaded.add(Receipt.fromJson(Map<String, dynamic>.from(item)));
          }
        }
        _memoryReceiptsFallback
          ..clear()
          ..addAll(loaded);
        return loaded;
      }

      // Eski sürüm şifresiz SharedPreferences fiş önbelleği varsa güvenli depoya taşı ve sil
      final prefs = await SharedPreferences.getInstance();
      final legacyJsonList = prefs.getStringList(_keyReceipts);
      if (legacyJsonList != null) {
        if (legacyJsonList.isNotEmpty) {
          final migrated = legacyJsonList
              .map((jsonStr) => Receipt.fromJson(jsonDecode(jsonStr)))
              .toList();
          await _saveEncryptedReceipts(migrated);
          await prefs.remove(_keyReceipts);
          return migrated;
        }
        await prefs.remove(_keyReceipts);
      }
    } catch (e) {
      debugPrint('Secure receipt cache read error: $e');
    }
    return List<Receipt>.from(_memoryReceiptsFallback);
  }

  static Future<void> _saveEncryptedReceipts(List<Receipt> receipts) async {
    _memoryReceiptsFallback
      ..clear()
      ..addAll(receipts);
    try {
      await SecureStorageService.writeJson(_keySecureReceipts, {
        'receipts': receipts.map((r) => r.toJson()).toList(),
      });
    } catch (e) {
      debugPrint('Secure receipt cache write error: $e');
    }
  }

  // Receipt Persistence
  static Future<void> saveReceipt(Receipt receipt) async {
    try {
      await _receiptsCollection.doc(receipt.id).set(receipt.toJson());
    } catch (e) {
      debugPrint('Firestore saveReceipt error: $e');
      final receipts = await _loadEncryptedReceipts();
      receipts.removeWhere((r) => r.id == receipt.id);
      receipts.insert(0, receipt);
      await _saveEncryptedReceipts(receipts);
    }
  }

  static Future<List<Receipt>> getReceipts({String? userId}) async {
    try {
      Query<Map<String, dynamic>> query = _receiptsCollection;
      if (userId != null) {
        query = query.where('userId', isEqualTo: userId);
      }
      final snapshot = await query.get();
      final list = snapshot.docs.map((doc) => Receipt.fromJson(doc.data())).toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    } catch (e) {
      debugPrint('Firestore getReceipts error: $e');
      final all = await _loadEncryptedReceipts();
      all.sort((a, b) => b.date.compareTo(a.date));
      if (userId != null) {
        return all.where((r) => r.userId == userId).toList();
      }
      return all;
    }
  }

  static Future<void> clearHistory({String? userId}) async {
    // Güvenlik: Firestore fişleri denetim izi niteliğindedir ve yalnızca yönetici tarafından
    // silinebilir (allow delete: if isAdmin()). İstemci yalnızca yerel şifreli önbelleği temizler.
    final current = await _loadEncryptedReceipts();
    if (userId != null) {
      current.removeWhere((r) => r.userId == userId);
      await _saveEncryptedReceipts(current);
    } else {
      _memoryReceiptsFallback.clear();
      try {
        await SecureStorageService.delete(_keySecureReceipts);
      } catch (e) {
        debugPrint('Secure receipt cache clear error: $e');
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyReceipts);
    } catch (_) {}
  }

  // Products Persistence
  static Future<void> saveProducts(List<Product> products) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = products.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList(_keyProducts, jsonList);
  }

  static Future<List<Product>?> getProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_keyProducts);
    if (jsonList == null) return null;

    try {
      return jsonList.map((jsonStr) {
        return Product.fromJson(jsonDecode(jsonStr));
      }).toList();
    } catch (e) {
      return null;
    }
  }

  // Auth Session Persistence
  // GUVENLIK: Auth verileri artik SharedPreferences'ta duz metin olarak saklanmiyor.
  // iOS Keychain / Android EncryptedSharedPreferences kullanilmaktadir.
  // Tum cagrilar SecureStorageService'e delege edilmistir.

  static Future<void> saveAuthSession(String username, String role) async {
    await SecureStorageService.saveAuthSession(username, role);
  }

  static Future<Map<String, String>?> getAuthSession() async {
    return SecureStorageService.getAuthSession();
  }

  static Future<void> clearAuthSession() async {
    await SecureStorageService.clearAuthSession();
  }

  // Theme Preference
  static Future<void> saveThemeMode(bool isDarkMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDarkMode, isDarkMode);
  }

  static Future<bool?> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDarkMode);
  }

  // Language Preference
  static Future<void> saveLanguage(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, languageCode);
  }

  static Future<String?> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLanguage);
  }
}
