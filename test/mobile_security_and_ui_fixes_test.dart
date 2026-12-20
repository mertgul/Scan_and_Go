import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/core/di/repository_locator.dart';
import 'package:scan_and_go/core/utils/secure_http_client.dart';
import 'package:scan_and_go/domain/repositories/i_store_repository.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/models/store.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/currency_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/home/widgets/home_header.dart';
import 'package:scan_and_go/screens/payment/widgets/psp_checkout_sheet.dart';
import 'package:scan_and_go/screens/payment/widgets/three_d_secure_dialog.dart';
import 'package:scan_and_go/services/payment_gateway_config_service.dart';
import 'package:scan_and_go/services/server_checkout_service.dart';

class _DelayedStoreRepository implements IStoreRepository {
  final Completer<Map<String, Map<String, dynamic>>> inventoryCompleter = Completer();

  @override
  Future<List<Store>> getStores({bool forceRefresh = false}) async => [];

  @override
  Future<Map<String, Map<String, dynamic>>> getStoreInventory(String storeId) =>
      inventoryCompleter.future;

  @override
  Future<void> updateStoreInventoryStock(String storeId, String productId, int newStock) async {}

  @override
  Future<List<Map<String, dynamic>>> getStockConflicts(List<Product> products) async => [];

  @override
  Future<void> saveStore(Store store) async {}
}

List<int> _makeMinimalDerCertWithSpki(List<int> spkiInnerBytes) {
  List<int> tlv(int tag, List<int> content) {
    return [tag, content.length, ...content];
  }

  final spki = tlv(0x30, spkiInnerBytes);
  final tbs = tlv(0x30, [
    ...tlv(0xA0, [0x02, 0x01, 0x02]), // version v3
    ...tlv(0x02, [0x01]), // serialNumber
    ...tlv(0x30, [0x06, 0x01, 0x00]), // signature alg
    ...tlv(0x30, [0x31, 0x00]), // issuer
    ...tlv(0x30, [0x17, 0x00]), // validity
    ...tlv(0x30, [0x31, 0x00]), // subject
    ...spki,
  ]);
  return tlv(0x30, [
    ...tbs,
    ...tlv(0x30, [0x06, 0x01, 0x00]),
    ...tlv(0x03, [0x00]),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
    RepositoryLocator.reset();
  });

  tearDown(() {
    RepositoryLocator.reset();
    PaymentGatewayConfigService.instance.resetForTesting();
    ServerCheckoutService.mockAdminProcessRefundHandler = null;
  });

  group('Security & State Fixes', () {
    test('SecureHttpClient.verifyCertificateDer verifies cert and SPKI SHA-256 pins', () {
      final spkiInner = [0x30, 0x03, 0x06, 0x01, 0x01, 0x03, 0x02, 0x00, 0xAA];
      final derCert = _makeMinimalDerCertWithSpki(spkiInner);
      final spkiFull = [0x30, spkiInner.length, ...spkiInner];

      final certPin = base64Encode(sha256.convert(derCert).bytes);
      final spkiPin = base64Encode(sha256.convert(spkiFull).bytes);
      final wrongPin = base64Encode(List<int>.filled(32, 7));

      expect(SecureHttpClient.verifyCertificateDer(derCert, pinsOverride: [certPin]), isTrue);
      expect(SecureHttpClient.verifyCertificateDer(derCert, pinsOverride: [spkiPin]), isTrue);
      expect(SecureHttpClient.verifyCertificateDer(derCert, pinsOverride: [wrongPin]), isFalse);
      // Placeholder-only pins fall back safely
      expect(
        SecureHttpClient.verifyCertificateDer(
          derCert,
          pinsOverride: ['placeholder_pin_44_chars_long_xxxxxxxxxxxxxx'],
        ),
        isTrue,
      );
    });

    test('CartProvider.setActiveStore clears cart immediately and blocks items while loading inventory', () async {
      final fakeRepo = _DelayedStoreRepository();
      RepositoryLocator.register(storeRepo: fakeRepo);

      final cart = CartProvider();
      final product = Product(
        id: 'prod_1',
        barcode: '8690000000001',
        name: 'Milk',
        turkishName: 'Süt',
        description: 'Milk',
        turkishDescription: 'Süt',
        price: 30.0,
        costPrice: 20.0,
        imageUrl: '',
        category: 'Dairy',
        turkishCategory: 'Süt',
        stockQuantity: 10,
      );

      expect(cart.addItem(product), isTrue);
      expect(cart.totalItems, 1);

      final store = Store(
        id: 's1',
        name: 'Test Store',
        address: 'Addr',
        latitude: 41.0,
        longitude: 29.0,
      );

      final future = cart.setActiveStore(store, isCatalogMode: false);
      // Immediately cleared & marked loading before await finishes
      expect(cart.totalItems, 0);
      expect(cart.isInventoryLoading, isTrue);
      expect(cart.isProductInStore(product), isFalse);

      fakeRepo.inventoryCompleter.complete({
        'prod_1': {'stockQuantity': 5, 'price': 35.0},
      });
      await future;

      expect(cart.isInventoryLoading, isFalse);
      expect(cart.isProductInStore(product), isTrue);
      expect(cart.getStoreProduct(product).price, 35.0);
    });

    test('PaymentGatewayConfigService parses Apple Pay underlying gateway', () {
      final service = PaymentGatewayConfigService.instance;
      service.applyMap({
        'defaultProvider': 'iyzico',
        'applePay': {
          'enabled': true,
          'gateway': 'paytr',
          'merchantId': 'merchant.com.scanandgo.test',
          'merchantName': 'Scan & Go',
          'countryCode': 'TR',
          'currencyCode': 'TRY',
        },
      });

      expect(service.applePay.gateway, 'paytr');
    });

    test('ServerCheckoutService.adminProcessRefund forwards payload to mock handler', () async {
      Map<String, dynamic>? captured;
      ServerCheckoutService.mockAdminProcessRefundHandler = (payload) async {
        captured = payload;
        return {'success': true, 'refundAmount': 45.0};
      };

      final res = await ServerCheckoutService.adminProcessRefund(
        requestId: 'req_1',
        action: 'approve',
        adminNotes: 'Onaylandı',
      );

      expect(res['success'], isTrue);
      expect(res['refundAmount'], 45.0);
      expect(captured?['data']?['requestId'], 'req_1');
      expect(captured?['data']?['action'], 'approve');
      expect(captured?['data']?['adminNotes'], 'Onaylandı');
    });
  });

  group('UI Overflow & Checkout Sheet Guards', () {
    testWidgets('HomeHeader and ThreeDSecureDialog render without overflow at 1.6x scale on narrow 320px width',
        (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocalizationProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => CurrencyProvider()),
          ],
          child: MaterialApp(
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(textScaler: const TextScaler.linear(1.6)),
                child: child!,
              );
            },
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Builder(
                    builder: (context) => Column(
                      children: [
                        HomeHeader(
                          localization: Provider.of<LocalizationProvider>(context),
                          themeProvider: Provider.of<ThemeProvider>(context),
                        ),
                        const ThreeDSecureDialog(
                          amount: 149.90,
                          cardLast4: '4242',
                          cardHolder: 'TEST USER',
                          isTurkish: true,
                          providerName: 'iyzico SuperLongProvider',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
    });

    testWidgets('PspCheckoutSheet requires opening checkoutUrl before verifying', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PspCheckoutSheet(
              provider: PaymentPspType.iyzico,
              session: PaymentSessionInitResult(
                sessionId: 'PAY-1',
                provider: 'iyzico',
                effectiveProvider: 'iyzico',
                purpose: 'checkout',
                amount: 99.5,
                mode: 'sandbox_api',
                checkoutUrl: 'https://sandbox-cpp.iyzipay.com/checkout/123',
              ),
              isTurkish: true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ödemeyi Doğrula'));
      await tester.pump();

      expect(
        find.text('Lütfen doğrulamadan önce 3D Secure ödeme sayfasını açıp işlemi tamamlayın.'),
        findsOneWidget,
      );
    });
  });
}
