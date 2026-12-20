import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/core/config/app_environment.dart';
import 'package:scan_and_go/core/errors/app_exception.dart';
import 'package:scan_and_go/models/cart_item.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/models/store.dart';
import 'package:scan_and_go/services/server_checkout_service.dart';
import 'package:scan_and_go/services/checkout_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleProduct = Product(
    id: 'prod_test_1',
    barcode: '8690504033324',
    name: 'Tam Yağlı Süt',
    turkishName: 'Tam Yağlı Süt',
    description: '1L Tam Yağlı Günlük Süt',
    turkishDescription: '1L Tam Yağlı Günlük Süt',
    price: 35.0,
    costPrice: 25.0,
    imageUrl: '',
    category: 'Dairy',
    turkishCategory: 'Süt Ürünleri',
    discountPrice: 30.0,
    stockQuantity: 50,
  );

  final sampleCartItem = CartItem(
    product: sampleProduct,
    quantity: 2,
  );

  final sampleStore = Store(
    id: 'store_kadikoy',
    name: 'Kadıköy Şubesi',
    address: 'Moda Cad. No:12',
    latitude: 40.9880,
    longitude: 29.0250,
    radiusInMeters: 50.0,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ServerCheckoutService.mockServerHandler = null;
    AppEnvironment.resetForTesting(AppFlavor.dev);
  });

  group('ServerCheckoutService Payload & Serialization Tests', () {
    test('buildPayload formats cart items securely without client price tampering', () {
      final payload = ServerCheckoutService.buildPayload(
        items: [sampleCartItem],
        activeStore: sampleStore,
        paymentMethod: 'Credit Card',
        promoCode: 'SAVE10',
        loyaltyPointsToUse: 50,
        cartStartTime: DateTime.parse('2026-09-04T18:00:00.000Z'),
        isFreeGiftUnlocked: false,
        explicitUserId: 'user_secure_123',
      );

      expect(payload, contains('data'));
      final data = payload['data'] as Map<String, dynamic>;
      expect(data['storeId'], equals('store_kadikoy'));
      expect(data['promoCode'], equals('SAVE10'));
      expect(data['loyaltyPointsToUse'], equals(50));
      expect(data['paymentMethod'], equals('Credit Card'));
      expect(data['userId'], equals('user_secure_123'));

      final items = data['items'] as List;
      expect(items.length, equals(1));
      expect(items[0]['productId'], equals('prod_test_1'));
      expect(items[0]['barcode'], equals('8690504033324'));
      expect(items[0]['quantity'], equals(2));
      // Client price is NOT sent in payload to prevent tampering
      expect(items[0].containsKey('price'), isFalse);
    });

    test('checkoutOnServer returns verified Receipt when server responds successfully', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': true,
          'receipt': {
            'id': 'SG-SERVER-TEST-001',
            'date': DateTime.now().toIso8601String(),
            'items': [
              {
                'product': sampleProduct.toJson(),
                'quantity': 2,
                'totalOriginalPrice': 70.0,
                'totalSavings': 10.0,
              }
            ],
            'subtotal': 70.0,
            'savings': 10.0,
            'tax': 6.0,
            'totalAmount': 66.0,
            'paymentMethod': 'Credit Card',
            'qrData': 'SG_GATE_v2|TEST_PAYLOAD|SIGNATURE',
            'userId': 'user_secure_123',
            'storeId': 'store_kadikoy',
            'auditStatus': 'none',
            'loyaltyDiscount': 0.0,
            'loyaltyPointsUsed': 0,
          },
        };
      };

      final receipt = await ServerCheckoutService.checkoutOnServer(
        items: [sampleCartItem],
        activeStore: sampleStore,
        paymentMethod: 'Credit Card',
        explicitUserId: 'user_secure_123',
      );

      expect(receipt.id, equals('SG-SERVER-TEST-001'));
      expect(receipt.totalAmount, equals(66.0));
      expect(receipt.subtotal, equals(70.0));
      expect(receipt.tax, equals(6.0));
      expect(receipt.qrData, contains('SG_GATE_v2'));
      expect(receipt.auditStatus, equals('none'));
    });

    test('checkoutOnServer throws descriptive Exception on server error response', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': false,
          'error': 'Katalogda kayıtlı olmayan ürün tespit edildi: Barkod 999999',
        };
      };

      expect(
        () async => await ServerCheckoutService.checkoutOnServer(
          items: [sampleCartItem],
          activeStore: sampleStore,
          paymentMethod: 'Credit Card',
        ),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'description',
          contains('Katalogda kayıtlı olmayan ürün'),
        )),
      );
    });

    test('CheckoutService seamlessly uses server receipt when available', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': true,
          'receipt': {
            'id': 'SG-AUTO-SERVER-RECEIPT-888',
            'date': DateTime.now().toIso8601String(),
            'items': [
              {
                'product': sampleProduct.toJson(),
                'quantity': 2,
                'totalOriginalPrice': 70.0,
                'totalSavings': 10.0,
              }
            ],
            'subtotal': 70.0,
            'savings': 10.0,
            'tax': 6.0,
            'totalAmount': 66.0,
            'paymentMethod': 'Cüzdan',
            'qrData': 'SG_GATE_v2|AUTO_PAYLOAD|AUTO_SIGN',
            'userId': 'mock_user',
            'storeId': 'store_kadikoy',
            'auditStatus': 'none',
          },
        };
      };

      final receipt = await CheckoutService.performCheckout(
        items: [sampleCartItem],
        subtotal: 70.0,
        totalSavings: 10.0,
        tax: 6.0,
        total: 66.0,
        totalItems: 2,
        isFreeGiftUnlocked: false,
        cartStartTime: null,
        activeStore: sampleStore,
        activeStoreInventory: {},
        paymentMethod: 'Cüzdan',
        preferServerCheckout: true,
      );

      expect(receipt.id, equals('SG-AUTO-SERVER-RECEIPT-888'));
      expect(receipt.totalAmount, equals(66.0));
      expect(receipt.paymentMethod, equals('Cüzdan'));
    });

    test('checkoutOnServer throws failed-precondition on insufficient wallet balance', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': false,
          'error': 'Yetersiz cüzdan bakiyesi. Gerekli: 66.00 TL, Mevcut: 10.00 TL',
        };
      };

      expect(
        () async => await ServerCheckoutService.checkoutOnServer(
          items: [sampleCartItem],
          activeStore: sampleStore,
          paymentMethod: 'Scan&Go Cüzdan',
        ),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'error',
          contains('Yetersiz cüzdan bakiyesi'),
        )),
      );
    });

    test('CheckoutService does not bypass server-side insufficient wallet balance with local fallback', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': false,
          'error': 'Yetersiz cüzdan bakiyesi. Gerekli: 66.00 TL, Mevcut: 0.00 TL',
        };
      };

      // Insecure fallback would swallow the error and create a local receipt.
      // Secure implementation MUST rethrow the error so user cannot purchase without balance.
      expect(
        () async => await CheckoutService.performCheckout(
          items: [sampleCartItem],
          subtotal: 70.0,
          totalSavings: 10.0,
          tax: 6.0,
          total: 66.0,
          totalItems: 2,
          isFreeGiftUnlocked: false,
          cartStartTime: null,
          activeStore: sampleStore,
          activeStoreInventory: {},
          paymentMethod: 'Scan&Go Cüzdan',
          preferServerCheckout: true,
        ),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'error',
          contains('Yetersiz cüzdan bakiyesi'),
        )),
      );
    });

    test('CheckoutService succeeds with wallet payment when balance is sufficient', () async {
      ServerCheckoutService.mockServerHandler = (payload) async {
        return {
          'success': true,
          'receipt': {
            'id': 'SG-WALLET-VERIFIED-777',
            'date': DateTime.now().toIso8601String(),
            'items': [
              {
                'product': sampleProduct.toJson(),
                'quantity': 2,
                'totalOriginalPrice': 70.0,
                'totalSavings': 10.0,
              }
            ],
            'subtotal': 70.0,
            'savings': 10.0,
            'tax': 6.0,
            'totalAmount': 66.0,
            'paymentMethod': 'Cüzdan',
            'qrData': 'SG_GATE_v2|PAYLOAD_WALLET|SIGNATURE',
            'userId': 'user_secure_123',
            'storeId': 'store_kadikoy',
            'auditStatus': 'none',
            'isServerVerified': true,
          },
        };
      };

      final receipt = await CheckoutService.performCheckout(
        items: [sampleCartItem],
        subtotal: 70.0,
        totalSavings: 10.0,
        tax: 6.0,
        total: 66.0,
        totalItems: 2,
        isFreeGiftUnlocked: false,
        cartStartTime: null,
        activeStore: sampleStore,
        activeStoreInventory: {},
        paymentMethod: 'Cüzdan',
        preferServerCheckout: true,
      );

      expect(receipt.id, equals('SG-WALLET-VERIFIED-777'));
      expect(receipt.paymentMethod, equals('Cüzdan'));
      expect(receipt.isServerVerified, isTrue);
      expect(receipt.totalAmount, equals(66.0));
    });

    test('CheckoutService refuses offline client fallback in Production when server is unreachable', () async {
      AppEnvironment.resetForTesting(AppFlavor.prod);
      ServerCheckoutService.mockServerHandler = (payload) async {
        throw Exception('SocketException: Network unreachable');
      };

      expect(
        () async => await CheckoutService.performCheckout(
          items: [sampleCartItem],
          subtotal: 70.0,
          totalSavings: 10.0,
          tax: 6.0,
          total: 66.0,
          totalItems: 2,
          isFreeGiftUnlocked: false,
          cartStartTime: null,
          activeStore: sampleStore,
          activeStoreInventory: {},
          paymentMethod: 'Credit Card',
          preferServerCheckout: true,
        ),
        throwsA(
          isA<SecurityValidationException>().having(
            (e) => e.code,
            'code',
            equals('SERVER_CHECKOUT_REQUIRED'),
          ),
        ),
      );
    });
  });
}
