import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/config/app_environment.dart';
import '../core/logging/telemetry_service.dart';
import 'server_checkout_service.dart';
import 'system_config_service.dart';

enum GateTokenStatus {
  valid,
  invalidSignature,
  expired,
  alreadyConsumed,
  malformedFormat,
}

class GateTokenValidationResult {
  final GateTokenStatus status;
  final String statusPrefix;
  final String receiptId;
  final int? expiry;
  final String? nonce;
  final String? signature;
  final String errorMessage;

  GateTokenValidationResult({
    required this.status,
    this.statusPrefix = '',
    this.receiptId = '',
    this.expiry,
    this.nonce,
    this.signature,
    this.errorMessage = '',
  });

  bool get isValid => status == GateTokenStatus.valid;
}

/// Çıkış kapısı, turnike ve sepet denetimi için kriptografik
/// HMAC-SHA256 imzalı ve Replay-Attack (tekrar okutma) korumalı token servisi.
class GateSecurityTokenService {
  /// Dinamik HMAC anahtarı (Firestore `/system/api_keys` dokümanından dinamik okunur)
  static String get _secretKey => SystemConfigService.instance.gateMasterSecretKey;

  // Replay Attack Koruması: Tek kullanımlık tüketilmiş Nonce (JTI) kayıt defteri
  static final Set<String> _consumedNonces = {};

  /// Tam 64 karakter hex HMAC-SHA256 imzası üretir.
  static String calculateSignature(String payload) {
    final keyBytes = utf8.encode(_secretKey);
    final hmac = Hmac(sha256, keyBytes);
    final digest = hmac.convert(utf8.encode(payload));
    return digest.toString();
  }

  /// Cloud Functions (`functions/index.js`) ile uyumlu 16 karakterlik kısa HMAC-SHA256 imzası üretir.
  static String calculateServerSignature(String payload) {
    return calculateSignature(payload).substring(0, 16);
  }

  /// `SG_GATE_v2` (7 parça) veya Dev/Test (5 parça) QR verisinden son geçerlilik zamanını (ms) ayrıştırır.
  static int? extractExpiryTimestamp(String qrData) {
    final parts = qrData.trim().split('|');
    if (parts.length == 7 && parts[0] == 'SG_GATE_v2') {
      return int.tryParse(parts[4]);
    }
    if (parts.length == 5) {
      return int.tryParse(parts[2]);
    }
    if (parts.length >= 3) {
      return int.tryParse(parts[2]);
    }
    return null;
  }

  /// Geliştirme ve test ortamları için çıkış geçiş token'ı üretir.
  /// Production ortamında turnike QR imzalama YALNIZCA Cloud Functions üzerinde yapılır;
  /// istemci tarafında çağrılması güvenlik gereği engellenmiştir.
  static String generateGateToken({
    required String statusPrefix,
    required String receiptId,
    Duration validDuration = const Duration(minutes: 2),
    String? customNonce,
  }) {
    if (AppEnvironment.isProduction) {
      throw StateError(
        'Güvenlik ihlali: Production ortamında istemci cihazında çıkış turnike tokenı üretilemez.',
      );
    }

    final expiry = DateTime.now().add(validDuration).millisecondsSinceEpoch;
    final nonce = customNonce ?? 'nc_${DateTime.now().microsecondsSinceEpoch}_${receiptId.hashCode.abs()}';

    // Format: statusPrefix|receiptId|expiry|nonce|signature
    final rawPayload = '$statusPrefix|$receiptId|$expiry|$nonce';
    final signature = calculateSignature(rawPayload);

    return '$rawPayload|$signature';
  }

  /// Okutulan QR token'ını kriptografik imza, süre ve Replay-Attack kontrolünden geçirir.
  ///
  /// Desteklenen formatlar:
  /// 1. Resmi Sunucu Formatı (7 parça): `SG_GATE_v2|receiptId|statusPrefix|issuedAt|expiresAt|nonce|signature16`
  /// 2. Dev/Test Formatı (5 parça, yalnızca non-prod): `statusPrefix|receiptId|expiry|nonce|signature`
  static GateTokenValidationResult verifyGateToken(
    String qrData, {
    bool markAsConsumed = true,
  }) {
    final parts = qrData.trim().split('|');

    String statusPrefix;
    String receiptId;
    String expiryStr;
    String nonce;
    String scannedSignature;
    String rawPayload;
    String expectedSignature;

    if (parts.length == 7 && parts[0] == 'SG_GATE_v2') {
      // Resmi Cloud Functions (functions/index.js) SG_GATE_v2 formatı
      receiptId = parts[1];
      statusPrefix = parts[2];
      final issuedAtStr = parts[3];
      expiryStr = parts[4];
      nonce = parts[5];
      scannedSignature = parts[6];

      rawPayload = '$receiptId|$statusPrefix|$issuedAtStr|$expiryStr|$nonce';
      expectedSignature = calculateServerSignature(rawPayload);
    } else if (parts.length == 5) {
      if (AppEnvironment.isProduction) {
        TelemetryService.logSecurity(
          'GateSecurityTokenService',
          'Production ortamında sunucu dışı (SG_GATE_v2 olmayan) QR formatı reddedildi.',
          metadata: {'receiptId': parts[1]},
        );
        return GateTokenValidationResult(
          status: GateTokenStatus.malformedFormat,
          errorMessage: 'Yalnızca sunucu imzalı SG_GATE_v2 geçiş kodları kabul edilir.',
        );
      }

      statusPrefix = parts[0];
      receiptId = parts[1];
      expiryStr = parts[2];
      nonce = parts[3];
      scannedSignature = parts[4];

      rawPayload = '$statusPrefix|$receiptId|$expiryStr|$nonce';
      expectedSignature = calculateSignature(rawPayload);
    } else {
      if (parts.length == 4) {
        TelemetryService.logSecurity(
          'GateSecurityTokenService',
          'Güvenlik dışı eski V1 QR token formatı reddedildi.',
          metadata: {'receiptId': parts[1]},
        );
      }
      return GateTokenValidationResult(
        status: GateTokenStatus.malformedFormat,
        errorMessage: 'Geçersiz veya eski QR kod biçimi.',
      );
    }

    final int expiry = int.tryParse(expiryStr) ?? 0;

    // 1. Kriptografik imza kontrolü
    if (scannedSignature != expectedSignature) {
      TelemetryService.logSecurity(
        'GateSecurityTokenService',
        'Sahte veya değiştirilmiş geçiş token\'ı tespit edildi!',
        metadata: {
          'receiptId': receiptId,
          'tokenLength': qrData.length,
        },
      );
      return GateTokenValidationResult(
        status: GateTokenStatus.invalidSignature,
        statusPrefix: statusPrefix,
        receiptId: receiptId,
        errorMessage: 'Güvenlik imzası geçersiz! Kod üzerinde oynanmış veya sahte olabilir.',
      );
    }

    // 2. Replay Attack kontrolü (Daha önce turnikeden geçilmiş mi?)
    if (_consumedNonces.contains(nonce)) {
      TelemetryService.logSecurity(
        'GateSecurityTokenService',
        'Daha önce kullanılmış geçiş token\'ı tekrar okutuldu (Replay Attack engellendi)!',
        metadata: {
          'receiptId': receiptId,
        },
      );
      return GateTokenValidationResult(
        status: GateTokenStatus.alreadyConsumed,
        statusPrefix: statusPrefix,
        receiptId: receiptId,
        nonce: nonce,
        errorMessage: 'Bu geçiş kodu daha önce kullanılmış! (Tekrar kullanım engellendi).',
      );
    }

    // 3. Süre aşımı kontrolü (TTL)
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now > expiry) {
      return GateTokenValidationResult(
        status: GateTokenStatus.expired,
        statusPrefix: statusPrefix,
        receiptId: receiptId,
        expiry: expiry,
        errorMessage: 'Bu geçiş kodunun süresi dolmuş. Lütfen kodu yenileyin.',
      );
    }

    // 4. Başarılı geçiş - Token'ı tüketildi olarak işaretle
    if (markAsConsumed) {
      _consumedNonces.add(nonce);
      TelemetryService.logInfo('GateSecurityTokenService', 'Geçiş onaylandı ve token tüketildi: $receiptId');
    }

    return GateTokenValidationResult(
      status: GateTokenStatus.valid,
      statusPrefix: statusPrefix,
      receiptId: receiptId,
      expiry: expiry,
      nonce: nonce,
      signature: scannedSignature,
    );
  }

  /// Asenkron merkezi sunucu destekli Replay-Attack doğrulaması.
  ///
  /// Doğrudan istemciden `consumed_gate_tokens` yazmak yerine (`allow write: if false`)
  /// Cloud Function (`consumeGateToken`) üzerinden atomik transaction ile tüketir;
  /// böylece tüm turnikelerde merkezi ve kalıcı tek kullanımlık koruması sağlanır.
  static Future<GateTokenValidationResult> verifyGateTokenAsync(
    String qrData, {
    bool markAsConsumed = true,
  }) async {
    final parts = qrData.trim().split('|');
    final bool delegateDirectToServerInProd = AppEnvironment.isProduction &&
        !SystemConfigService.instance.hasServerGateKey;

    late GateTokenValidationResult result;
    if (delegateDirectToServerInProd) {
      // Production ortamında personel cihazına HMAC master anahtarı indirilmeden
      // format ve süre ön kontrolü yapılıp kriptografik imza + replay doğrulaması
      // doğrudan merkezi Cloud Function (`consumeGateToken`) üzerinde yürütülür.
      if (parts.length != 7 || parts[0] != 'SG_GATE_v2') {
        return GateTokenValidationResult(
          status: GateTokenStatus.malformedFormat,
          errorMessage: 'Yalnızca sunucu imzalı SG_GATE_v2 geçiş kodları kabul edilir.',
        );
      }
      final expiry = int.tryParse(parts[4]) ?? 0;
      if (DateTime.now().millisecondsSinceEpoch > expiry) {
        return GateTokenValidationResult(
          status: GateTokenStatus.expired,
          statusPrefix: parts[2],
          receiptId: parts[1],
          expiry: expiry,
          errorMessage: 'Bu geçiş kodunun süresi dolmuş. Lütfen kodu yenileyin.',
        );
      }
      if (_consumedNonces.contains(parts[5])) {
        return GateTokenValidationResult(
          status: GateTokenStatus.alreadyConsumed,
          statusPrefix: parts[2],
          receiptId: parts[1],
          errorMessage: 'Bu geçiş kodu daha önce kullanılmış! (Tekrar kullanım engellendi).',
        );
      }
      result = GateTokenValidationResult(
        status: GateTokenStatus.valid,
        statusPrefix: parts[2],
        receiptId: parts[1],
        expiry: expiry,
        nonce: parts[5],
        signature: parts[6],
      );
    } else {
      // 1. Hızlı yerel format, imza, süre ve bellek içi ön kontrol (henüz tüketme)
      result = verifyGateToken(qrData, markAsConsumed: false);
      if (!result.isValid) return result;
    }

    if (result.nonce != null) {
      // 2. Merkezi Cloud Function (`consumeGateToken`) ile atomik tüketim
      try {
        final serverResult = await ServerCheckoutService.consumeGateToken(
          qrData: qrData,
          markAsConsumed: markAsConsumed,
        );
        final bool validOnServer = serverResult['valid'] == true;
        final String statusStr = (serverResult['status'] ?? '').toString();

        if (!validOnServer) {
          if (statusStr == 'alreadyConsumed') {
            _consumedNonces.add(result.nonce!);
            TelemetryService.logSecurity(
              'GateSecurityTokenService',
              'Merkezi sunucuda daha önce tüketilmiş geçiş token\'ı tespit edildi!',
              metadata: {'receiptId': result.receiptId},
            );
            return GateTokenValidationResult(
              status: GateTokenStatus.alreadyConsumed,
              statusPrefix: result.statusPrefix,
              receiptId: result.receiptId,
              nonce: result.nonce,
              errorMessage: (serverResult['errorMessage'] as String?) ??
                  'Bu geçiş kodu daha önce kullanılmış! (Tekrar kullanım engellendi).',
            );
          }
          return GateTokenValidationResult(
            status: statusStr == 'expired'
                ? GateTokenStatus.expired
                : (statusStr == 'malformedFormat'
                    ? GateTokenStatus.malformedFormat
                    : GateTokenStatus.invalidSignature),
            statusPrefix: result.statusPrefix,
            receiptId: result.receiptId,
            nonce: result.nonce,
            errorMessage: (serverResult['errorMessage'] as String?) ??
                'Sunucu geçiş kodunu reddetti.',
          );
        }

        if (markAsConsumed) {
          _consumedNonces.add(result.nonce!);
          TelemetryService.logInfo(
            'GateSecurityTokenService',
            'Geçiş merkezi sunucu tarafından onaylandı ve tüketildi: ${result.receiptId}',
          );
        }
        return result;
      } catch (e) {
        if (AppEnvironment.isProduction) {
          TelemetryService.logSecurity(
            'GateSecurityTokenService',
            'Production ortamında merkezi turnike doğrulama sunucusuna ulaşılamadı.',
            metadata: {'receiptId': result.receiptId, 'error': e.toString()},
          );
          return GateTokenValidationResult(
            status: GateTokenStatus.invalidSignature,
            statusPrefix: result.statusPrefix,
            receiptId: result.receiptId,
            nonce: result.nonce,
            errorMessage:
                'Merkezi turnike doğrulama sunucusuna ulaşılamadı. İnternet bağlantısını kontrol edin.',
          );
        }

        // Dev/Staging ortamında ağ/sunucu yoksa salt okunur Firestore kontrolü + bellek içi tüketim
        try {
          final docSnap = await FirebaseFirestore.instance
              .collection('consumed_gate_tokens')
              .doc(result.nonce!)
              .get();
          if (docSnap.exists) {
            _consumedNonces.add(result.nonce!);
            return GateTokenValidationResult(
              status: GateTokenStatus.alreadyConsumed,
              statusPrefix: result.statusPrefix,
              receiptId: result.receiptId,
              nonce: result.nonce,
              errorMessage: 'Bu geçiş kodu daha önce kullanılmış! (Tekrar kullanım engellendi).',
            );
          }
        } catch (_) {}

        if (markAsConsumed) {
          _consumedNonces.add(result.nonce!);
        }
        if (kDebugMode) {
          debugPrint('[GateSecurityTokenService] Dev/Staging fallback modunda doğrulandı: $e');
        }
      }
    }

    return result;
  }

  /// Tüketilmiş token önbelleğini temizler (Testler veya günlük bakım için).
  static void clearConsumedNonces() {
    _consumedNonces.clear();
  }
}
