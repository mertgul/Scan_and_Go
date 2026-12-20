import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/cart_item.dart';
import '../models/receipt.dart';
import '../models/store.dart';
import '../core/utils/secure_http_client.dart';

/// Firebase Cloud Functions üzerinden güvenli sunucu taraflı ödeme ve fiş üretim servisi.
/// İstemci tarafı fiyat/fiş tahrifatını engellemek için tüm hesaplamaları sunucuda yapar.
class PaymentSessionInitResult {
  final String sessionId;
  final String provider;
  final String effectiveProvider;
  final String purpose;
  final double amount;
  final String mode; // 'live' | 'sandbox_api' | 'sandbox_simulation'
  final String? checkoutUrl;
  final String? clientSecret;
  final String? publishableKey;
  final String? paymentIntentId;
  final String? iyzicoToken;
  final String? paytrToken;

  const PaymentSessionInitResult({
    required this.sessionId,
    required this.provider,
    required this.effectiveProvider,
    required this.purpose,
    required this.amount,
    required this.mode,
    this.checkoutUrl,
    this.clientSecret,
    this.publishableKey,
    this.paymentIntentId,
    this.iyzicoToken,
    this.paytrToken,
  });

  factory PaymentSessionInitResult.fromJson(Map<String, dynamic> json) {
    return PaymentSessionInitResult(
      sessionId: (json['sessionId'] ?? '').toString(),
      provider: (json['provider'] ?? 'stripe').toString(),
      effectiveProvider: (json['effectiveProvider'] ?? json['provider'] ?? 'stripe').toString(),
      purpose: (json['purpose'] ?? 'checkout').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      mode: (json['mode'] ?? 'sandbox_simulation').toString(),
      checkoutUrl: json['checkoutUrl'] as String?,
      clientSecret: json['clientSecret'] as String?,
      publishableKey: json['publishableKey'] as String?,
      paymentIntentId: json['paymentIntentId'] as String?,
      iyzicoToken: json['iyzicoToken'] as String?,
      paytrToken: json['paytrToken'] as String?,
    );
  }
}

class PaymentVerificationResult {
  final bool success;
  final Receipt? receipt;
  final double? newBalance;
  final String? gatewayTransactionId;

  const PaymentVerificationResult({
    required this.success,
    this.receipt,
    this.newBalance,
    this.gatewayTransactionId,
  });
}

class ServerCheckoutService {
  static const String region = 'us-central1';
  static const String projectId = 'scan-go-3802d';
  static String functionUrl = 'https://$region-$projectId.cloudfunctions.net/checkoutCart';

  /// Birim testlerinde sahte sunucu yanıtı simüle edebilmek için test kancası
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? mockServerHandler;

  /// Birim testlerinde merkezi replay-attack tüketim yanıtını simüle etmek için test kancası
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(String qrData, bool markAsConsumed)? mockConsumeGateTokenHandler;

  /// Birim testlerinde PSP oturum başlatmayı simüle etmek için test kancası
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? mockCreatePaymentSessionHandler;

  /// Birim testlerinde PSP ödeme doğrulamayı simüle etmek için test kancası
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(String sessionId)? mockVerifyPaymentHandler;

  /// Birim testlerinde yönetici iade işlemini simüle etmek için test kancası
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)? mockAdminProcessRefundHandler;

  /// Sepet verilerini Cloud Function'ın beklediği güvenli formata dönüştürür.
  /// İstemcideki manipüle edilebilir toplam tutar gönderilmez, sadece ürün kimlikleri ve adetleri gönderilir.
  static Map<String, dynamic> buildPayload({
    required List<CartItem> items,
    required Store? activeStore,
    required String paymentMethod,
    String? promoCode,
    int loyaltyPointsToUse = 0,
    DateTime? cartStartTime,
    bool isFreeGiftUnlocked = false,
    String? explicitUserId,
  }) {
    final clientItems = items.map((it) {
      return {
        'productId': it.product.id,
        'barcode': it.product.barcode,
        'quantity': it.quantity,
      };
    }).toList();

    String? currentUid = explicitUserId;
    if (currentUid == null) {
      try {
        currentUid = FirebaseAuth.instance.currentUser?.uid;
      } catch (_) {}
    }

    return {
      'data': {
        'items': clientItems,
        'storeId': activeStore?.id,
        'promoCode': promoCode,
        'loyaltyPointsToUse': loyaltyPointsToUse,
        'paymentMethod': paymentMethod,
        'cartStartTime': cartStartTime?.toIso8601String(),
        'isFreeGiftUnlocked': isFreeGiftUnlocked,
        'userId': currentUid,
      }
    };
  }

  /// Sunucu üzerindeki `checkoutCart` Cloud Function'ını çağırır.
  /// Başarılı olursa sunucu tarafından üretilmiş ve Firestore'a kaydedilmiş resmi `Receipt` döner.
  static Future<Receipt> checkoutOnServer({
    required List<CartItem> items,
    required Store? activeStore,
    required String paymentMethod,
    String? promoCode,
    int loyaltyPointsToUse = 0,
    DateTime? cartStartTime,
    bool isFreeGiftUnlocked = false,
    String? explicitUserId,
  }) async {
    final payload = buildPayload(
      items: items,
      activeStore: activeStore,
      paymentMethod: paymentMethod,
      promoCode: promoCode,
      loyaltyPointsToUse: loyaltyPointsToUse,
      cartStartTime: cartStartTime,
      isFreeGiftUnlocked: isFreeGiftUnlocked,
      explicitUserId: explicitUserId,
    );

    // Test simülasyonu varsa öncelikle onu çalıştır
    if (mockServerHandler != null) {
      final mockResponse = await mockServerHandler!(payload);
      if (mockResponse['success'] == true && mockResponse['receipt'] != null) {
        return Receipt.fromJson(mockResponse['receipt'] as Map<String, dynamic>);
      } else {
        throw Exception(mockResponse['error'] ?? 'Sunucu doğrulaması başarısız oldu.');
      }
    }

    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        idToken = await currentUser.getIdToken();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (idToken != null) {
      headers['Authorization'] = 'Bearer $idToken';
    }

    final response = await SecureHttpClient.post(
      Uri.parse(functionUrl),
      headers: headers,
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 12),
    );

    if (response.statusCode == 200) {
      final responseBody = jsonDecode(response.body) as Map<String, dynamic>;
      final result = responseBody['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true && result['receipt'] != null) {
        return Receipt.fromJson(result['receipt'] as Map<String, dynamic>);
      }
    }

    // Hata durumunda Cloud Function hatasını ayrıştır
    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'Sunucu doğrulaması başarısız oldu (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Sunucu ödeme hatası: HTTP ${response.statusCode}');
    }
  }

  /// Turnike geçiş QR kodunu istemcide anahtar ifşası yapmadan sunucudan güvenle yeniler.
  static Future<String> renewGateToken({required String receiptId}) async {
    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        idToken = await currentUser.getIdToken();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final payload = {
      'data': {
        'receiptId': receiptId,
      }
    };

    final renewUrl = 'https://$region-$projectId.cloudfunctions.net/renewGateToken';
    try {
      final response = await SecureHttpClient.post(
        Uri.parse(renewUrl),
        headers: headers,
        body: jsonEncode(payload),
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final result = body['result'] as Map<String, dynamic>?;
        if (result != null && result['success'] == true && result['qrData'] != null) {
          return result['qrData'] as String;
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[ServerCheckoutService] renewGateToken sunucu çağrısı başarısız, yerel fallback: $e');
    }

    return '';
  }

  /// Cüzdan bakiyesini sunucu üzerinden atomik transaction ile yükler.
  static Future<double> topUpWallet({required double amount}) async {
    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        idToken = await currentUser.getIdToken();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final payload = {
      'data': {
        'amount': amount,
      }
    };

    final topUpUrl = 'https://$region-$projectId.cloudfunctions.net/topUpWallet';
    final response = await SecureHttpClient.post(
      Uri.parse(topUpUrl),
      headers: headers,
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 10),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true && result['newBalance'] != null) {
        return (result['newBalance'] as num).toDouble();
      }
    }

    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'Bakiye yükleme başarısız oldu (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Sunucu bakiye yükleme hatası: HTTP ${response.statusCode}');
    }
  }

  /// Turnike geçiş token'ını sunucudaki `consumeGateToken` Cloud Function'ı üzerinden
  /// merkezi ve atomik transaction ile tüketir (`consumed_gate_tokens`).
  static Future<Map<String, dynamic>> consumeGateToken({
    required String qrData,
    bool markAsConsumed = true,
  }) async {
    if (mockConsumeGateTokenHandler != null) {
      return await mockConsumeGateTokenHandler!(qrData, markAsConsumed);
    }

    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        idToken = await currentUser.getIdToken();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final consumeUrl = 'https://$region-$projectId.cloudfunctions.net/consumeGateToken';
    final response = await SecureHttpClient.post(
      Uri.parse(consumeUrl),
      headers: headers,
      body: jsonEncode({
        'data': {
          'qrData': qrData,
          'markAsConsumed': markAsConsumed,
        },
      }),
      timeout: const Duration(seconds: 10),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null) return result;
    }

    throw Exception('Merkezi turnike token doğrulama hatası (HTTP ${response.statusCode})');
  }

  /// Ortak sepette (Shared Cart) kişisel pay ödemesini sunucuda doğrular ve imzalı fiş döndürür.
  static Future<Receipt> paySharedCartShare({
    required String sharedCartId,
    required String paymentMethod,
    String? paymentSessionId,
    String? explicitUserId,
  }) async {
    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        idToken = await currentUser.getIdToken();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final shareUrl = 'https://$region-$projectId.cloudfunctions.net/paySharedCartShare';
    final response = await SecureHttpClient.post(
      Uri.parse(shareUrl),
      headers: headers,
      body: jsonEncode({
        'data': {
          'sharedCartId': sharedCartId,
          'paymentMethod': paymentMethod,
          'paymentSessionId': ?paymentSessionId,
          'userId': ?explicitUserId,
        },
      }),
      timeout: const Duration(seconds: 12),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true && result['receipt'] != null) {
        return Receipt.fromJson(result['receipt'] as Map<String, dynamic>);
      }
    }

    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'Ortak sepet sunucu ödemesi başarısız (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Ortak sepet sunucu ödeme hatası: HTTP ${response.statusCode}');
    }
  }

  /// Seçilen PSP (Stripe / iyzico / PayTR / Apple Pay / Google Pay) için sunucuda ödeme oturumu başlatır.
  static Future<PaymentSessionInitResult> createPaymentSession({
    required String provider,
    String purpose = 'checkout',
    List<CartItem> items = const [],
    Store? activeStore,
    String? promoCode,
    int loyaltyPointsToUse = 0,
    DateTime? cartStartTime,
    bool isFreeGiftUnlocked = false,
    double? topUpAmount,
    String? sharedCartId,
    Map<String, dynamic>? walletToken,
    String? underlyingProvider,
    String? explicitUserId,
  }) async {
    final clientItems = items.map((it) => {
      'productId': it.product.id,
      'barcode': it.product.barcode,
      'quantity': it.quantity,
    }).toList();

    String? currentUid = explicitUserId;
    if (currentUid == null) {
      try {
        currentUid = FirebaseAuth.instance.currentUser?.uid;
      } catch (_) {}
    }

    final payload = {
      'data': {
        'provider': provider,
        'purpose': purpose,
        'items': clientItems,
        'storeId': activeStore?.id,
        'promoCode': promoCode,
        'loyaltyPointsToUse': loyaltyPointsToUse,
        'cartStartTime': cartStartTime?.toIso8601String(),
        'isFreeGiftUnlocked': isFreeGiftUnlocked,
        'topUpAmount': ?topUpAmount,
        'sharedCartId': ?sharedCartId,
        'walletToken': ?walletToken,
        'underlyingProvider': ?underlyingProvider,
        'userId': ?currentUid,
      },
    };

    if (mockCreatePaymentSessionHandler != null) {
      final res = await mockCreatePaymentSessionHandler!(payload);
      return PaymentSessionInitResult.fromJson(res);
    }

    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) idToken = await currentUser.getIdToken();
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final url = 'https://$region-$projectId.cloudfunctions.net/createPaymentSession';
    final response = await SecureHttpClient.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 15),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true) {
        return PaymentSessionInitResult.fromJson(result);
      }
    }

    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'Ödeme oturumu başlatılamadı (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Ödeme oturumu başlatma hatası: HTTP ${response.statusCode}');
    }
  }

  /// Başlatılan ödeme oturumunu PSP API/Webhook üzerinden sunucuda doğrular ve tamamlar.
  static Future<PaymentVerificationResult> verifyAndCompletePayment({
    required String sessionId,
    String? explicitUserId,
  }) async {
    if (mockVerifyPaymentHandler != null) {
      final res = await mockVerifyPaymentHandler!(sessionId);
      return PaymentVerificationResult(
        success: res['success'] == true,
        receipt: res['receipt'] != null ? Receipt.fromJson(res['receipt'] as Map<String, dynamic>) : null,
        newBalance: (res['newBalance'] as num?)?.toDouble(),
        gatewayTransactionId: res['gatewayTransactionId'] as String?,
      );
    }

    String? currentUid = explicitUserId;
    if (currentUid == null) {
      try {
        currentUid = FirebaseAuth.instance.currentUser?.uid;
      } catch (_) {}
    }

    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) idToken = await currentUser.getIdToken();
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final url = 'https://$region-$projectId.cloudfunctions.net/verifyAndCompletePayment';
    final response = await SecureHttpClient.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode({
        'data': {
          'sessionId': sessionId,
          'userId': ?currentUid,
        },
      }),
      timeout: const Duration(seconds: 15),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true) {
        return PaymentVerificationResult(
          success: true,
          receipt: result['receipt'] != null
              ? Receipt.fromJson(result['receipt'] as Map<String, dynamic>)
              : null,
          newBalance: (result['newBalance'] as num?)?.toDouble(),
          gatewayTransactionId: result['gatewayTransactionId'] as String?,
        );
      }
    }

    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'Ödeme doğrulanamadı (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Ödeme doğrulama hatası: HTTP ${response.statusCode}');
    }
  }

  /// Yönetici iade onay/ret işlemini `adminProcessRefund` Cloud Function üzerinden atomik yürütür.
  static Future<Map<String, dynamic>> adminProcessRefund({
    required String requestId,
    required String action,
    String? adminNotes,
  }) async {
    final payload = {
      'data': {
        'requestId': requestId,
        'action': action,
        'adminNotes': adminNotes ?? '',
      },
    };

    if (mockAdminProcessRefundHandler != null) {
      return await mockAdminProcessRefundHandler!(payload);
    }

    String? idToken;
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) idToken = await currentUser.getIdToken();
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase idToken alma hatası: $e');
    }

    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';

    final url = 'https://$region-$projectId.cloudfunctions.net/adminProcessRefund';
    final response = await SecureHttpClient.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode(payload),
      timeout: const Duration(seconds: 15),
    );

    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final result = body['result'] as Map<String, dynamic>?;
      if (result != null && result['success'] == true) {
        return result;
      }
    }

    try {
      final errorJson = jsonDecode(response.body);
      final errorMsg = errorJson['error']?['message'] ?? 'İade işlemi başarısız (HTTP ${response.statusCode})';
      throw Exception(errorMsg);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Sunucu iade hatası: HTTP ${response.statusCode}');
    }
  }
}
