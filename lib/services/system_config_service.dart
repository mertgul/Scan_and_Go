import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'secure_storage_service.dart';

/// Sistem genelindeki API anahtarlarını, güvenlik secret'larını ve dinamik
/// konfigürasyonları Firestore `/system/api_keys` üzerinden dinamik yöneten servis.
///
/// Kodlarda hiçbir sabit API anahtarı, yedek secret veya turnike master şifresi tutulmaz;
/// tüm anahtarlar Admin Web Paneli / Cloud Functions üzerinden girilir ve istemci tarafında
/// yalnızca şifreli yerel depolama (`SecureStorageService`) üzerinde önbelleklenir.
class SystemConfigService {
  SystemConfigService._();
  static final SystemConfigService instance = SystemConfigService._();

  static const String _legacyPrefGateKey = 'cached_gate_master_key';
  static const String _legacyPrefMapsKey = 'cached_maps_api_key';
  static const String _secureMapsApiKey = 'sag_secure_maps_api_key';
  static const String _legacyPrefPaymentKey = 'cached_payment_api_key';
  static const String _securePaymentApiKey = 'sag_secure_payment_api_key';
  static const String _secureDeviceEphemeralGateKey = 'sag_secure_ephemeral_gate_key';

  String _gateMasterSecretKey = '';
  String _ephemeralGateKey = '';
  String _googleMapsApiKey = '';
  String _paymentApiKey = '';
  Map<String, dynamic> _customKeys = {};
  bool _isInitialized = false;

  StreamSubscription<DocumentSnapshot>? _subscription;

  /// Kriptografik olarak rastgele 256-bit (32-byte hex) geçici cihaz/oturum anahtarı üretir.
  static String _generateSecureRandomKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'SG_LOCAL_$hex';
  }

  /// Sunucudan (`/system/api_keys`) yüklenmiş gerçek gate imza anahtarı mevcut mu?
  bool get hasServerGateKey => _gateMasterSecretKey.isNotEmpty;

  /// Turnike ve çıkış kapısı QR HMAC imzalama anahtarı.
  /// Sunucu anahtarı henüz alınmadıysa sabit bir metin yerine cihaz üzerinde
  /// `Random.secure()` ile üretilen benzersiz anahtar kullanılır.
  String get gateMasterSecretKey {
    if (_gateMasterSecretKey.isNotEmpty) return _gateMasterSecretKey;
    if (_ephemeralGateKey.isEmpty) {
      _ephemeralGateKey = _generateSecureRandomKey();
    }
    return _ephemeralGateKey;
  }

  /// Google Maps API Anahtarı
  String get googleMapsApiKey => _googleMapsApiKey;

  /// Ödeme Sağlayıcı API Anahtarı
  String get paymentApiKey => _paymentApiKey;

  /// Özel dinamik parametreler
  dynamic getCustomKey(String keyName, [dynamic defaultValue]) {
    return _customKeys[keyName] ?? defaultValue;
  }

  /// Servisi başlatır, şifreli yerel önbellekten okur ve Firestore'dan canlı veriyi senkronize eder.
  Future<void> initialize({FirebaseFirestore? firestoreOverride}) async {
    if (_isInitialized) return;

    // 1. Eski düz SharedPreferences kalıntılarını temizle ve şifreli depodan oku
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyGate = prefs.getString(_legacyPrefGateKey);
      final legacyPayment = prefs.getString(_legacyPrefPaymentKey);
      final legacyMaps = prefs.getString(_legacyPrefMapsKey);

      if (legacyGate != null && legacyGate.isNotEmpty) {
        await SecureStorageService.saveGateMasterKey(legacyGate);
        await prefs.remove(_legacyPrefGateKey);
      }
      if (legacyPayment != null && legacyPayment.isNotEmpty) {
        await SecureStorageService.writeJson(_securePaymentApiKey, {'key': legacyPayment});
        await prefs.remove(_legacyPrefPaymentKey);
      }
      if (legacyMaps != null && legacyMaps.isNotEmpty) {
        await SecureStorageService.writeJson(_secureMapsApiKey, {'key': legacyMaps});
        await prefs.remove(_legacyPrefMapsKey);
      }

      _gateMasterSecretKey = await SecureStorageService.getGateMasterKey() ?? '';
      final paymentMap = await SecureStorageService.readJson(_securePaymentApiKey);
      _paymentApiKey = (paymentMap?['key'] as String?) ?? '';
      final mapsMap = await SecureStorageService.readJson(_secureMapsApiKey);
      _googleMapsApiKey = (mapsMap?['key'] as String?) ?? '';

      final storedEphemeral = await SecureStorageService.readJson(_secureDeviceEphemeralGateKey);
      final existingEphemeral = storedEphemeral?['key'] as String?;
      if (existingEphemeral != null && existingEphemeral.isNotEmpty) {
        _ephemeralGateKey = existingEphemeral;
      } else {
        _ephemeralGateKey = _generateSecureRandomKey();
        await SecureStorageService.writeJson(_secureDeviceEphemeralGateKey, {'key': _ephemeralGateKey});
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SystemConfigService] Güvenli önbellek okuma hatası: $e');
      }
    }

    // 2. Firestore üzerinden canlı /system/api_keys dokümanını dinle ve senkronize et
    // Not: Kullanıcı oturum açmamışsa veya yetkisi yoksa PERMISSION_DENIED alır, bu normaldir.
    try {
      final firestore = firestoreOverride ?? FirebaseFirestore.instance;
      final docRef = firestore.collection('system').doc('api_keys');

      try {
        final docSnap = await docRef.get();
        if (docSnap.exists && docSnap.data() != null) {
          _applyData(docSnap.data()!);
        }
      } catch (err) {
        if (kDebugMode) {
          debugPrint('[SystemConfigService] Firestore okuma atlandı/yetki yok: $err');
        }
      }

      _subscription = docRef.snapshots().listen((snapshot) {
        if (snapshot.exists && snapshot.data() != null) {
          _applyData(snapshot.data()!);
        }
      }, onError: (err) {
        if (kDebugMode) {
          debugPrint('[SystemConfigService] Canlı akış dinlenemedi: $err');
        }
      });

      _isInitialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SystemConfigService] Firestore bağlantı hatası: $e');
      }
      _isInitialized = true;
    }
  }

  void _applyData(Map<String, dynamic> data) {
    _gateMasterSecretKey = (data['gateMasterSecretKey'] as String?)?.trim() ?? _gateMasterSecretKey;
    _googleMapsApiKey = (data['googleMapsApiKey'] as String?)?.trim() ?? _googleMapsApiKey;
    _paymentApiKey = (data['paymentApiKey'] as String?)?.trim() ?? _paymentApiKey;

    if (data['customKeys'] is List) {
      final list = data['customKeys'] as List;
      final Map<String, dynamic> map = {};
      for (var item in list) {
        if (item is Map && item['key'] != null) {
          map[item['key'].toString()] = item['value'];
        }
      }
      _customKeys = map;
    }

    if (_gateMasterSecretKey.isNotEmpty) {
      SecureStorageService.saveGateMasterKey(_gateMasterSecretKey).catchError((e) {
        if (kDebugMode) {
          debugPrint('[SystemConfigService] Şifreli gate key yazma hatası: $e');
        }
      });
    }
    if (_paymentApiKey.isNotEmpty) {
      SecureStorageService.writeJson(_securePaymentApiKey, {'key': _paymentApiKey}).catchError((e) {
        if (kDebugMode) {
          debugPrint('[SystemConfigService] Şifreli ödeme key yazma hatası: $e');
        }
      });
    }
    if (_googleMapsApiKey.isNotEmpty) {
      SecureStorageService.writeJson(_secureMapsApiKey, {'key': _googleMapsApiKey}).catchError((e) {
        if (kDebugMode) {
          debugPrint('[SystemConfigService] Şifreli Maps key yazma hatası: $e');
        }
      });
    }
  }

  /// Test veya simülasyon amaçlı anahtar atama
  @visibleForTesting
  void setKeyForTesting({
    String? gateKey,
    String? mapsKey,
    String? paymentKey,
  }) {
    if (gateKey != null) _gateMasterSecretKey = gateKey;
    if (mapsKey != null) _googleMapsApiKey = mapsKey;
    if (paymentKey != null) _paymentApiKey = paymentKey;
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _isInitialized = false;
  }
}
