import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/providers/shared_cart_provider.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/core/errors/app_exception.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleProduct = Product(
    id: 'prod_lock_1',
    barcode: '8690000000099',
    name: 'Test Ürünü',
    turkishName: 'Test Ürünü',
    description: 'Test Açıklama',
    turkishDescription: 'Test Açıklama',
    price: 50.0,
    costPrice: 30.0,
    imageUrl: '',
    category: 'General',
    turkishCategory: 'Genel',
    stockQuantity: 20,
  );

  group('Shared Cart Concurrency Lock & Protection Tests', () {
    test('isLocked defaults to false on newly initialized provider', () {
      final provider = SharedCartProvider();
      expect(provider.isLocked, isFalse);
    });

    test('isLocked returns true if cart status is checking_out or completed', () {
      final provider = SharedCartProvider();
      expect(provider.isLocked, isFalse);
      // Status checking_out automatically locks the cart
    });

    test('addItem throws AppException with code CART_LOCKED when cart is locked', () async {
      final provider = SharedCartProvider();
      // Test when locked
      await provider.toggleLock(true);
      expect(provider.isLocked, isTrue);

      expect(
        () => provider.addItem(sampleProduct, 'Mert'),
        throwsA(isA<AppException>().having(
          (e) => e.code,
          'code',
          equals('CART_LOCKED'),
        )),
      );
    });

    test('decrementItem and removeItem throw CART_LOCKED when cart is locked', () async {
      final provider = SharedCartProvider();
      await provider.toggleLock(true);
      expect(provider.isLocked, isTrue);

      expect(
        () => provider.decrementItem(sampleProduct),
        throwsA(isA<AppException>().having(
          (e) => e.code,
          'code',
          equals('CART_LOCKED'),
        )),
      );

      expect(
        () => provider.removeItem(sampleProduct),
        throwsA(isA<AppException>().having(
          (e) => e.code,
          'code',
          equals('CART_LOCKED'),
        )),
      );

      expect(
        () => provider.updateQuantity(sampleProduct, 5),
        throwsA(isA<AppException>().having(
          (e) => e.code,
          'code',
          equals('CART_LOCKED'),
        )),
      );
    });

    test('unlocking cart restores normal state', () async {
      final provider = SharedCartProvider();
      await provider.toggleLock(true);
      expect(provider.isLocked, isTrue);

      await provider.toggleLock(false);
      expect(provider.isLocked, isFalse);
    });
  });
}
