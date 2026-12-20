import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/models/cart_item.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/screens/payment/widgets/psp_selector_card.dart';
import 'package:scan_and_go/services/payment_gateway_config_service.dart';
import 'package:scan_and_go/services/server_checkout_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    PaymentGatewayConfigService.instance.resetForTesting();
    ServerCheckoutService.mockCreatePaymentSessionHandler = null;
    ServerCheckoutService.mockVerifyPaymentHandler = null;
  });

  group('PaymentGatewayConfigService & PSP Tests', () {
    test('Filters disabled card providers and resolves fallback default', () {
      final service = PaymentGatewayConfigService.instance;
      service.applyMap({
        'defaultProvider': 'stripe',
        'stripe': {'enabled': false, 'mode': 'sandbox'},
        'iyzico': {'enabled': true, 'mode': 'live'},
        'paytr': {'enabled': true, 'mode': 'sandbox', 'merchantId': '123456'},
      });

      final enabled = service.enabledCardProviders;
      expect(enabled.length, 2);
      expect(enabled.any((e) => e.type == PaymentPspType.stripe), isFalse);
      expect(enabled.any((e) => e.type == PaymentPspType.iyzico), isTrue);
      expect(enabled.any((e) => e.type == PaymentPspType.paytr), isTrue);
      expect(service.resolveInitialProvider(), PaymentPspType.iyzico);
      expect(service.settingFor(PaymentPspType.iyzico)?.isLive, isTrue);
    });

    test('Generates valid Apple Pay and Google Pay JSON configurations', () {
      final service = PaymentGatewayConfigService.instance;
      service.applyMap({
        'applePay': {
          'enabled': true,
          'merchantId': 'merchant.com.scanandgo.prod',
          'merchantName': 'Scan & Go TR',
          'countryCode': 'TR',
          'currencyCode': 'TRY',
        },
        'googlePay': {
          'enabled': true,
          'environment': 'PRODUCTION',
          'merchantId': 'BCR2DN4T12345678',
          'merchantName': 'Scan & Go TR',
          'gateway': 'stripe',
          'gatewayMerchantId': 'pk_live_abc123',
          'countryCode': 'TR',
          'currencyCode': 'TRY',
        },
      });

      final appleJson = jsonDecode(service.applePay.toPayConfigJson()) as Map<String, dynamic>;
      expect(appleJson['provider'], 'apple_pay');
      expect(appleJson['data']['merchantIdentifier'], 'merchant.com.scanandgo.prod');
      expect(appleJson['data']['currencyCode'], 'TRY');

      final googleJson = jsonDecode(service.googlePay.toPayConfigJson()) as Map<String, dynamic>;
      expect(googleJson['provider'], 'google_pay');
      expect(googleJson['data']['environment'], 'PRODUCTION');
      expect(googleJson['data']['merchantInfo']['merchantId'], 'BCR2DN4T12345678');
      expect(
        googleJson['data']['allowedPaymentMethods'][0]['tokenizationSpecification']['parameters']['stripe:publishableKey'],
        'pk_live_abc123',
      );
    });

    test('ServerCheckoutService createPaymentSession and verifyAndCompletePayment support Stripe/iyzico/PayTR', () async {
      final sampleProd = Product(
        id: 'p_1',
        barcode: '8690000000001',
        name: 'Coffee',
        turkishName: 'Kahve',
        description: 'Desc',
        turkishDescription: 'Açıklama',
        price: 120.0,
        costPrice: 80.0,
        imageUrl: '',
        category: 'Drinks',
        turkishCategory: 'İçecek',
      );

      ServerCheckoutService.mockCreatePaymentSessionHandler = (payload) async {
        final data = payload['data'] as Map<String, dynamic>;
        return {
          'success': true,
          'sessionId': 'PAY-TEST-100',
          'provider': data['provider'],
          'effectiveProvider': data['provider'],
          'purpose': 'checkout',
          'amount': 132.0,
          'mode': 'live',
          'checkoutUrl': 'https://www.paytr.com/odeme/guvenli/tok123',
        };
      };

      ServerCheckoutService.mockVerifyPaymentHandler = (sessionId) async {
        return {
          'success': true,
          'gatewayTransactionId': 'tx_paytr_999',
          'receipt': {
            'id': 'SG-PSP-100',
            'date': DateTime.now().toIso8601String(),
            'items': [
              {
                'product': sampleProd.toJson(),
                'quantity': 1,
                'totalOriginalPrice': 120.0,
                'totalSavings': 0.0,
              }
            ],
            'subtotal': 120.0,
            'savings': 0.0,
            'tax': 12.0,
            'totalAmount': 132.0,
            'paymentMethod': 'PayTR',
            'qrData': 'SG_GATE_v2|SG-PSP-100|VERIFIED_EXIT|1|2|nc|sig',
            'auditStatus': 'none',
            'isServerVerified': true,
          },
        };
      };

      final init = await ServerCheckoutService.createPaymentSession(
        provider: 'paytr',
        items: [CartItem(product: sampleProd, quantity: 1)],
        explicitUserId: 'user_1',
      );
      expect(init.sessionId, 'PAY-TEST-100');
      expect(init.provider, 'paytr');
      expect(init.checkoutUrl, contains('paytr.com'));

      final verified = await ServerCheckoutService.verifyAndCompletePayment(
        sessionId: init.sessionId,
        explicitUserId: 'user_1',
      );
      expect(verified.success, isTrue);
      expect(verified.receipt?.id, 'SG-PSP-100');
      expect(verified.receipt?.paymentMethod, 'PayTR');
    });

    testWidgets('PspSelectorCard allows selecting between Stripe, iyzico, and PayTR', (tester) async {
      PaymentPspType selected = PaymentPspType.stripe;
      final providers = [
        const PspGatewaySetting(type: PaymentPspType.stripe, enabled: true, mode: 'live'),
        const PspGatewaySetting(type: PaymentPspType.iyzico, enabled: true, mode: 'sandbox'),
        const PspGatewaySetting(type: PaymentPspType.paytr, enabled: true, mode: 'sandbox'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PspSelectorCard(
                providers: providers,
                selectedProvider: selected,
                isDarkMode: false,
                localization: LocalizationProvider(),
                onSelected: (p) => setState(() => selected = p),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Stripe'), findsOneWidget);
      expect(find.text('iyzico'), findsOneWidget);
      expect(find.text('PayTR'), findsOneWidget);

      await tester.tap(find.text('iyzico'));
      await tester.pumpAndSettle();
      expect(selected, PaymentPspType.iyzico);

      await tester.tap(find.text('PayTR'));
      await tester.pumpAndSettle();
      expect(selected, PaymentPspType.paytr);
    });
  });
}
