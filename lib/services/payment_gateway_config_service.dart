import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

enum PaymentPspType {
  stripe('stripe', 'Stripe'),
  iyzico('iyzico', 'iyzico'),
  paytr('paytr', 'PayTR');

  final String id;
  final String displayName;
  const PaymentPspType(this.id, this.displayName);

  static PaymentPspType fromId(String? id) {
    switch (id?.toLowerCase().trim()) {
      case 'iyzico':
        return PaymentPspType.iyzico;
      case 'paytr':
        return PaymentPspType.paytr;
      case 'stripe':
      default:
        return PaymentPspType.stripe;
    }
  }
}

class PspGatewaySetting {
  final PaymentPspType type;
  final bool enabled;
  final String mode; // 'sandbox' | 'live'
  final String publicKeyOrMerchantId;

  const PspGatewaySetting({
    required this.type,
    required this.enabled,
    required this.mode,
    this.publicKeyOrMerchantId = '',
  });

  bool get isLive => mode == 'live';
}

class ApplePaySettings {
  final bool enabled;
  final String merchantId;
  final String merchantName;
  final String gateway;
  final String countryCode;
  final String currencyCode;

  const ApplePaySettings({
    required this.enabled,
    required this.merchantId,
    required this.merchantName,
    this.gateway = 'stripe',
    required this.countryCode,
    required this.currencyCode,
  });

  String toPayConfigJson() {
    return jsonEncode({
      'provider': 'apple_pay',
      'data': {
        'merchantIdentifier': merchantId,
        'displayName': merchantName,
        'merchantCapabilities': ['3DS', 'debit', 'credit'],
        'supportedNetworks': ['visa', 'masterCard', 'amex', 'troy'],
        'countryCode': countryCode,
        'currencyCode': currencyCode,
      },
    });
  }
}

class GooglePaySettings {
  final bool enabled;
  final String environment; // 'TEST' | 'PRODUCTION'
  final String merchantId;
  final String merchantName;
  final String gateway;
  final String gatewayMerchantId;
  final String countryCode;
  final String currencyCode;

  const GooglePaySettings({
    required this.enabled,
    required this.environment,
    required this.merchantId,
    required this.merchantName,
    required this.gateway,
    required this.gatewayMerchantId,
    required this.countryCode,
    required this.currencyCode,
  });

  String toPayConfigJson() {
    final effectiveGateway = gateway == 'stripe' ? 'stripe' : 'example';
    final tokenizationParams = effectiveGateway == 'stripe'
        ? {
            'gateway': 'stripe',
            'stripe:version': '2024-06-20',
            'stripe:publishableKey': gatewayMerchantId.isNotEmpty
                ? gatewayMerchantId
                : 'pk_test_placeholder',
          }
        : {
            'gateway': effectiveGateway,
            'gatewayMerchantId': gatewayMerchantId.isNotEmpty
                ? gatewayMerchantId
                : merchantId,
          };

    return jsonEncode({
      'provider': 'google_pay',
      'data': {
        'environment': environment == 'PRODUCTION' ? 'PRODUCTION' : 'TEST',
        'apiVersion': 2,
        'apiVersionMinor': 0,
        'allowedPaymentMethods': [
          {
            'type': 'CARD',
            'tokenizationSpecification': {
              'type': 'PAYMENT_GATEWAY',
              'parameters': tokenizationParams,
            },
            'parameters': {
              'allowedAuthMethods': ['PAN_ONLY', 'CRYPTOGRAM_3DS'],
              'allowedCardNetworks': ['VISA', 'MASTERCARD', 'AMEX'],
            },
          },
        ],
        'merchantInfo': {
          'merchantId': merchantId,
          'merchantName': merchantName,
        },
        'transactionInfo': {
          'countryCode': countryCode,
          'currencyCode': currencyCode,
        },
      },
    });
  }
}

/// Firestore `system/payment_gateways` dokümanından aktif ödeme sağlayıcılarını
/// (Stripe, iyzico, PayTR, Apple Pay, Google Pay) gerçek zamanlı senkronize eder.
/// Gizli anahtarlar (Secret Key / Salt) ASLA burada okunmaz veya tutulmaz.
class PaymentGatewayConfigService extends ChangeNotifier {
  PaymentGatewayConfigService._();
  static final PaymentGatewayConfigService instance = PaymentGatewayConfigService._();

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;

  PaymentPspType _defaultProvider = PaymentPspType.stripe;
  Map<PaymentPspType, PspGatewaySetting> _cardProviders = {
    PaymentPspType.stripe: const PspGatewaySetting(
      type: PaymentPspType.stripe,
      enabled: true,
      mode: 'sandbox',
    ),
    PaymentPspType.iyzico: const PspGatewaySetting(
      type: PaymentPspType.iyzico,
      enabled: true,
      mode: 'sandbox',
    ),
    PaymentPspType.paytr: const PspGatewaySetting(
      type: PaymentPspType.paytr,
      enabled: true,
      mode: 'sandbox',
    ),
  };

  ApplePaySettings _applePay = const ApplePaySettings(
    enabled: true,
    merchantId: 'merchant.com.scanandgo.app',
    merchantName: 'Scan & Go',
    countryCode: 'TR',
    currencyCode: 'TRY',
  );

  GooglePaySettings _googlePay = const GooglePaySettings(
    enabled: true,
    environment: 'TEST',
    merchantId: '01234567890123456789',
    merchantName: 'Scan & Go',
    gateway: 'stripe',
    gatewayMerchantId: '',
    countryCode: 'TR',
    currencyCode: 'TRY',
  );

  PaymentPspType get defaultProvider => _defaultProvider;
  ApplePaySettings get applePay => _applePay;
  GooglePaySettings get googlePay => _googlePay;

  List<PspGatewaySetting> get enabledCardProviders {
    final enabled = _cardProviders.values.where((p) => p.enabled).toList();
    return enabled;
  }

  PspGatewaySetting? settingFor(PaymentPspType type) => _cardProviders[type];

  PaymentPspType resolveInitialProvider() {
    final def = _cardProviders[_defaultProvider];
    if (def != null && def.enabled) return _defaultProvider;
    final enabled = enabledCardProviders;
    return enabled.isNotEmpty ? enabled.first.type : PaymentPspType.stripe;
  }

  Future<void> initialize({FirebaseFirestore? firestoreOverride}) async {
    try {
      final firestore = firestoreOverride ?? FirebaseFirestore.instance;
      final docRef = firestore.collection('system').doc('payment_gateways');
      final snap = await docRef.get();
      if (snap.exists && snap.data() != null) {
        applyMap(snap.data()!);
      }
      _subscription?.cancel();
      _subscription = docRef.snapshots().listen((s) {
        if (s.exists && s.data() != null) {
          applyMap(s.data()!);
        }
      }, onError: (e) {
        if (kDebugMode) debugPrint('[PaymentGatewayConfigService] Akış hatası: $e');
      });
    } catch (e) {
      if (kDebugMode) debugPrint('[PaymentGatewayConfigService] Varsayılan ayarlarla devam ediliyor: $e');
    }
  }

  void applyMap(Map<String, dynamic> data) {
    _defaultProvider = PaymentPspType.fromId(data['defaultProvider']?.toString());

    final stripeMap = (data['stripe'] as Map?) ?? {};
    final iyzicoMap = (data['iyzico'] as Map?) ?? {};
    final paytrMap = (data['paytr'] as Map?) ?? {};

    _cardProviders = {
      PaymentPspType.stripe: PspGatewaySetting(
        type: PaymentPspType.stripe,
        enabled: stripeMap['enabled'] != false,
        mode: (stripeMap['mode'] ?? 'sandbox').toString(),
        publicKeyOrMerchantId: (stripeMap['publishableKey'] ?? '').toString(),
      ),
      PaymentPspType.iyzico: PspGatewaySetting(
        type: PaymentPspType.iyzico,
        enabled: iyzicoMap['enabled'] != false,
        mode: (iyzicoMap['mode'] ?? 'sandbox').toString(),
      ),
      PaymentPspType.paytr: PspGatewaySetting(
        type: PaymentPspType.paytr,
        enabled: paytrMap['enabled'] != false,
        mode: (paytrMap['mode'] ?? 'sandbox').toString(),
        publicKeyOrMerchantId: (paytrMap['merchantId'] ?? '').toString(),
      ),
    };

    final appleMap = (data['applePay'] as Map?) ?? {};
    _applePay = ApplePaySettings(
      enabled: appleMap['enabled'] != false,
      merchantId: (appleMap['merchantId'] ?? 'merchant.com.scanandgo.app').toString(),
      merchantName: (appleMap['merchantName'] ?? 'Scan & Go').toString(),
      gateway: (appleMap['gateway'] ?? data['defaultProvider'] ?? 'stripe').toString(),
      countryCode: (appleMap['countryCode'] ?? 'TR').toString(),
      currencyCode: (appleMap['currencyCode'] ?? 'TRY').toString(),
    );

    final googleMap = (data['googlePay'] as Map?) ?? {};
    _googlePay = GooglePaySettings(
      enabled: googleMap['enabled'] != false,
      environment: (googleMap['environment'] ?? 'TEST').toString(),
      merchantId: (googleMap['merchantId'] ?? '01234567890123456789').toString(),
      merchantName: (googleMap['merchantName'] ?? 'Scan & Go').toString(),
      gateway: (googleMap['gateway'] ?? 'stripe').toString(),
      gatewayMerchantId: (googleMap['gatewayMerchantId'] ??
              stripeMap['publishableKey'] ??
              '')
          .toString(),
      countryCode: (googleMap['countryCode'] ?? 'TR').toString(),
      currencyCode: (googleMap['currencyCode'] ?? 'TRY').toString(),
    );

    notifyListeners();
  }

  Future<void> cancelSubscription() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }

  @visibleForTesting
  void resetForTesting() {
    applyMap({});
  }
}
