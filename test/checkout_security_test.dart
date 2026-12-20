import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/models/cart_item.dart';
import 'package:scan_and_go/core/errors/app_exception.dart';
import 'package:scan_and_go/services/checkout_security_validator.dart';
import 'package:scan_and_go/services/default_products.dart';
import 'package:scan_and_go/data/datasources/local/local_storage_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sampleProd1 = Product(
  id: 'prod_100',
  barcode: '8690000000100',
  name: 'Item A',
  turkishName: 'Ürün A',
  description: 'Desc',
  turkishDescription: 'Açıklama',
  price: 100.0,
  costPrice: 60.0,
  imageUrl: 'https://example.com/a.jpg',
  category: 'General',
  turkishCategory: 'Genel',
  stockQuantity: 10,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageEngine.initialize();
    await LocalStorageEngine.saveProducts([...defaultProducts, sampleProd1]);
  });

  group('CheckoutSecurityValidator Tests', () {
    test('Validates and recalculates legitimate cart totals accurately', () {
      final items = [CartItem(product: sampleProd1, quantity: 2)]; // 2 * 100 = 200 TL
      // Subtotal: 200 TL, TotalSavings: 0, Tax (10%): 20 TL, Total: 220 TL

      final result = CheckoutSecurityValidator.validateAndRecalculate(
        items: items,
        clientSubtotal: 200.0,
        clientTotal: 220.0,
        promoDiscountPercent: 0.0,
        loyaltyDiscount: 0.0,
        activeStore: null,
        activeStoreInventory: {},
      );

      expect(result.verifiedSubtotal, 200.0);
      expect(result.verifiedTax, 20.0);
      expect(result.verifiedTotal, 220.0);
    });

    test('Catches and rejects client price tampering attempt', () {
      final items = [CartItem(product: sampleProd1, quantity: 1)]; // Price is 100 TL
      // Client maliciously attempts to pay 1.0 TL instead of 110.0 TL (100 + 10 tax)

      expect(
        () => CheckoutSecurityValidator.validateAndRecalculate(
          items: items,
          clientSubtotal: 1.0,
          clientTotal: 1.0, // Tampered!
          promoDiscountPercent: 0.0,
          loyaltyDiscount: 0.0,
          activeStore: null,
          activeStoreInventory: {},
        ),
        throwsA(isA<SecurityValidationException>()),
      );
    });

    test('Rejects unknown products not in catalog', () {
      final fakeProd = sampleProd1.copyWith(
        id: 'fake_prod',
        barcode: '9999999999999',
      );
      final items = [CartItem(product: fakeProd, quantity: 1)];

      expect(
        () => CheckoutSecurityValidator.validateAndRecalculate(
          items: items,
          clientSubtotal: 100.0,
          clientTotal: 110.0,
          promoDiscountPercent: 0.0,
          loyaltyDiscount: 0.0,
          activeStore: null,
          activeStoreInventory: {},
        ),
        throwsA(isA<SecurityValidationException>()),
      );
    });

    test('Rejects unknown products even if marked as weighted', () {
      final fakeWeightedProd = sampleProd1.copyWith(
        id: 'fake_weighted',
        barcode: '9999999999999',
        isWeighted: true,
        price: 0.01,
      );
      final items = [CartItem(product: fakeWeightedProd, quantity: 1)];

      expect(
        () => CheckoutSecurityValidator.validateAndRecalculate(
          items: items,
          clientSubtotal: 0.01,
          clientTotal: 0.01,
          promoDiscountPercent: 0.0,
          loyaltyDiscount: 0.0,
          activeStore: null,
          activeStoreInventory: {},
        ),
        throwsA(
          isA<SecurityValidationException>().having((e) => e.code, 'code', 'UNKNOWN_PRODUCT'),
        ),
      );
    });

    test('Rejects checkout with empty cart', () {
      expect(
        () => CheckoutSecurityValidator.validateAndRecalculate(
          items: [],
          clientSubtotal: 0.0,
          clientTotal: 0.0,
          promoDiscountPercent: 0.0,
          loyaltyDiscount: 0.0,
          activeStore: null,
          activeStoreInventory: {},
        ),
        throwsA(isA<SecurityValidationException>()),
      );
    });

    test('Rejects invalid or negative quantities', () {
      final items = [CartItem(product: sampleProd1, quantity: -1)];
      expect(
        () => CheckoutSecurityValidator.validateAndRecalculate(
          items: items,
          clientSubtotal: -100.0,
          clientTotal: -110.0,
          promoDiscountPercent: 0.0,
          loyaltyDiscount: 0.0,
          activeStore: null,
          activeStoreInventory: {},
        ),
        throwsA(isA<SecurityValidationException>()),
      );
    });
  });
}
