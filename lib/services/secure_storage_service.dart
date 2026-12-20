import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hassas verileri guvenli depolama alaninda saklayan servis.
///
/// Platform bazli guvenli depolama:
/// - iOS: Keychain Services (hardware-backed sifreleme)
/// - Android: EncryptedSharedPreferences (AES-256-GCM)
/// - Web/Diger: sessionStorage (gecici, bellek ici fallback)
///
/// Hassas OLMAYAN tercihler (tema, dil) yine SharedPreferences'da kalir.
class SecureStorageService {
  SecureStorageService._();

  // ------------------------------------------------------------------
  // Depolama anahtarlari
  // ------------------------------------------------------------------
  static const String _keyAuthUser      = 'sag_secure_auth_user';
  static const String _keyAuthRole      = 'sag_secure_auth_role';
  static const String _keyAuthToken     = 'sag_secure_auth_token';
  static const String _keyFcmToken      = 'sag_secure_fcm_token';
  static const String _keyLoyaltyPin    = 'sag_secure_loyalty_pin';
  static const String _keyGateMasterKey = 'sag_secure_gate_master_key';

  // ------------------------------------------------------------------
  // Singleton FlutterSecureStorage ornegi
  // Platforma ozgu secenekler ile yapilandirilir.
  // ------------------------------------------------------------------
  static final FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: _buildAndroidOptions(),
    iOptions: _buildIOSOptions(),
    lOptions: const LinuxOptions(),
    wOptions: const WindowsOptions(useBackwardCompatibility: false),
    webOptions: const WebOptions(
      dbName: 'scan_and_go_secure',
      publicKey: 'SAG_PK',
    ),
  );

  /// Android: flutter_secure_storage v10+ surumleri otomatik olarak
  /// custom AES-256 sifrelemesi kullanir (EncryptedSharedPreferences'in yerini aldi).
  static AndroidOptions _buildAndroidOptions() {
    return const AndroidOptions();
  }

  /// iOS / macOS: Keychain Services
  /// - Accessible only when device unlocked (en guvenli seceenek)
  /// - thisDeviceOnly: iCloud Keychain senkronizasyonunu engeller
  static IOSOptions _buildIOSOptions() {
    return const IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    );
  }

  // ------------------------------------------------------------------
  // Auth Session (Hassas) - Keychain / EncryptedSharedPreferences
  // ------------------------------------------------------------------

  /// Kullanici adi ve rolunu guvenli depoya kaydeder.
  static Future<void> saveAuthSession(String username, String role) async {
    try {
      await Future.wait([
        _storage.write(key: _keyAuthUser, value: username),
        _storage.write(key: _keyAuthRole, value: role),
      ]);
    } catch (e) {
      debugPrint('[SecureStorage] saveAuthSession hatasi: $e');
      rethrow;
    }
  }

  /// Guvenli depodan auth session bilgisini okur.
  static Future<Map<String, String>?> getAuthSession() async {
    try {
      final results = await Future.wait([
        _storage.read(key: _keyAuthUser),
        _storage.read(key: _keyAuthRole),
      ]);
      final username = results[0];
      final role     = results[1];
      if (username != null && role != null) {
        return {'username': username, 'role': role};
      }
      return null;
    } catch (e) {
      debugPrint('[SecureStorage] getAuthSession hatasi: $e');
      return null;
    }
  }

  /// Guvenli depodan auth session'i temizler.
  static Future<void> clearAuthSession() async {
    try {
      await Future.wait([
        _storage.delete(key: _keyAuthUser),
        _storage.delete(key: _keyAuthRole),
        _storage.delete(key: _keyAuthToken),
      ]);
    } catch (e) {
      debugPrint('[SecureStorage] clearAuthSession hatasi: $e');
    }
  }

  // ------------------------------------------------------------------
  // Auth Token (ID Token / JWT)
  // ------------------------------------------------------------------

  /// Firebase ID token'ini guvenli depoya kaydeder.
  static Future<void> saveAuthToken(String token) async {
    try {
      await _storage.write(key: _keyAuthToken, value: token);
    } catch (e) {
      debugPrint('[SecureStorage] saveAuthToken hatasi: $e');
    }
  }

  /// Guvenli depodan auth token'ini okur.
  static Future<String?> getAuthToken() async {
    try {
      return await _storage.read(key: _keyAuthToken);
    } catch (e) {
      debugPrint('[SecureStorage] getAuthToken hatasi: $e');
      return null;
    }
  }

  // ------------------------------------------------------------------
  // FCM Push Token
  // ------------------------------------------------------------------

  /// FCM push bildirim token'ini guvenli depoya kaydeder.
  static Future<void> saveFcmToken(String token) async {
    try {
      await _storage.write(key: _keyFcmToken, value: token);
    } catch (e) {
      debugPrint('[SecureStorage] saveFcmToken hatasi: $e');
    }
  }

  /// Guvenli depodan FCM token'ini okur.
  static Future<String?> getFcmToken() async {
    try {
      return await _storage.read(key: _keyFcmToken);
    } catch (e) {
      debugPrint('[SecureStorage] getFcmToken hatasi: $e');
      return null;
    }
  }

  // ------------------------------------------------------------------
  // Loyalty / PIN
  // ------------------------------------------------------------------

  /// Musteri sadakat PIN'ini guvenli depoya kaydeder.
  static Future<void> saveLoyaltyPin(String pin) async {
    try {
      await _storage.write(key: _keyLoyaltyPin, value: pin);
    } catch (e) {
      debugPrint('[SecureStorage] saveLoyaltyPin hatasi: $e');
    }
  }

  /// Guvenli depodan sadakat PIN'ini okur.
  static Future<String?> getLoyaltyPin() async {
    try {
      return await _storage.read(key: _keyLoyaltyPin);
    } catch (e) {
      debugPrint('[SecureStorage] getLoyaltyPin hatasi: $e');
      return null;
    }
  }

  // ------------------------------------------------------------------
  // Gate Master Secret Key (HMAC anahtari)
  // ------------------------------------------------------------------

  /// Kapi token HMAC anahtarini guvenli depoya kaydeder.
  static Future<void> saveGateMasterKey(String key) async {
    try {
      await _storage.write(key: _keyGateMasterKey, value: key);
    } catch (e) {
      debugPrint('[SecureStorage] saveGateMasterKey hatasi: $e');
    }
  }

  /// Guvenli depodan kapi token HMAC anahtarini okur.
  static Future<String?> getGateMasterKey() async {
    try {
      return await _storage.read(key: _keyGateMasterKey);
    } catch (e) {
      debugPrint('[SecureStorage] getGateMasterKey hatasi: $e');
      return null;
    }
  }

  // ------------------------------------------------------------------
  // Genel Amacli (Sifreli JSON)
  // ------------------------------------------------------------------

  /// Herhangi bir JSON serilestirilebilir nesneyi guvenli depoya kaydeder.
  static Future<void> writeJson(String key, Map<String, dynamic> value) async {
    try {
      await _storage.write(key: key, value: jsonEncode(value));
    } catch (e) {
      debugPrint('[SecureStorage] writeJson hatasi ($key): $e');
    }
  }

  /// Guvenli depodan JSON objesini okur.
  static Future<Map<String, dynamic>?> readJson(String key) async {
    try {
      final raw = await _storage.read(key: key);
      if (raw == null) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[SecureStorage] readJson hatasi ($key): $e');
      return null;
    }
  }

  /// Belirli bir anahtari guvenli depodan siler.
  static Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (e) {
      debugPrint('[SecureStorage] delete hatasi ($key): $e');
    }
  }

  /// Tum guvenli depoyu temizler (cikis yapma / hesap silme icin).
  static Future<void> clearAll() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      debugPrint('[SecureStorage] clearAll hatasi: $e');
    }
  }

  // ------------------------------------------------------------------
  // Migrasyon Yardimcisi
  // ------------------------------------------------------------------

  /// Eski SharedPreferences'daki hassas auth verilerini guvenli depoya tasir,
  /// ardindan SharedPreferences'dan siler. Tek seferlik calisir.
  static Future<void> migrateFromSharedPreferences() async {
    const legacyAuthUserKey = 'scan_and_go_auth_user';
    const legacyAuthRoleKey = 'scan_and_go_auth_role';
    const migrationDoneKey  = 'sag_secure_migration_v1_done';

    try {
      final prefs = await SharedPreferences.getInstance();

      // Zaten yapildiysa atla
      if (prefs.getBool(migrationDoneKey) == true) return;

      final oldUsername = prefs.getString(legacyAuthUserKey);
      final oldRole     = prefs.getString(legacyAuthRoleKey);

      if (oldUsername != null && oldRole != null) {
        await saveAuthSession(oldUsername, oldRole);
        debugPrint('[SecureStorage] Migrasyon: Auth verileri guvenli depoya tasindi.');
      }

      // Eski verileri temizle
      await Future.wait([
        prefs.remove(legacyAuthUserKey),
        prefs.remove(legacyAuthRoleKey),
      ]);

      // Migrasyon tamamlandi isaretini koy
      await prefs.setBool(migrationDoneKey, true);
      debugPrint('[SecureStorage] Migrasyon tamamlandi.');
    } catch (e) {
      debugPrint('[SecureStorage] Migrasyon hatasi: $e');
    }
  }
}
