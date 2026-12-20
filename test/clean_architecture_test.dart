import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/core/logging/telemetry_service.dart';
import 'package:scan_and_go/core/errors/app_exception.dart';
import 'package:scan_and_go/core/di/repository_locator.dart';
import 'package:scan_and_go/data/datasources/local/local_storage_engine.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/models/coupon.dart';
import 'package:scan_and_go/models/store.dart';
import 'package:scan_and_go/domain/usecases/scan_product_usecase.dart';
import 'package:scan_and_go/domain/usecases/apply_coupon_usecase.dart';
import 'package:scan_and_go/domain/usecases/get_store_inventory_usecase.dart';
import 'package:scan_and_go/data/repositories/product_repository_impl.dart';
import 'package:scan_and_go/data/repositories/coupon_repository_impl.dart';
import 'package:scan_and_go/data/repositories/store_repository_impl.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageEngine.initialize();
    RepositoryLocator.reset();
  });

  group('Clean Architecture & Telemetry Tests', () {
    test('TelemetryService records and formats logs properly', () {
      TelemetryService.clearLogs();
      TelemetryService.logInfo('TestTag', 'Test info message');
      TelemetryService.logError('TestTag', 'Test error occurred', error: 'SampleError');

      expect(TelemetryService.logs.length, 2);
      expect(TelemetryService.logs.first.level, LogLevel.info);
      expect(TelemetryService.logs.last.level, LogLevel.error);

      final exported = TelemetryService.exportDiagnosticLogs();
      expect(exported, contains('Test info message'));
      expect(exported, contains('SampleError'));
    });

    test('AppException subclasses convey meaningful codes and metadata', () {
      final notFound = ProductNotFoundException('123456');
      expect(notFound.code, 'PRODUCT_NOT_FOUND');
      expect(notFound.details['barcode'], '123456');

      final stockErr = InsufficientStockException(
        productId: 'prod_1',
        availableStock: 2,
        requestedStock: 5,
      );
      expect(stockErr.code, 'INSUFFICIENT_STOCK');
      expect(stockErr.details['availableStock'], 2);
    });

    test('LocalStorageEngine indexes products in memory for O(1) retrieval', () async {
      final sampleProd = Product(
        id: 'indexed_1',
        barcode: '8690000000001',
        name: 'Indexed Product',
        turkishName: 'İndekslenmiş Ürün',
        description: 'Test description',
        turkishDescription: 'Test açıklama',
        price: 25.0,
        costPrice: 15.0,
        imageUrl: 'https://example.com/item.jpg',
        category: 'Snacks',
        turkishCategory: 'Atıştırmalık',
        itemPluCode: '00099',
      );

      await LocalStorageEngine.putProduct(sampleProd);

      expect(LocalStorageEngine.getProductById('indexed_1'), isNotNull);
      expect(LocalStorageEngine.getProductByBarcode('8690000000001'), isNotNull);
      expect(LocalStorageEngine.getProductByPlu('00099'), isNotNull);
      expect(LocalStorageEngine.getProductByBarcode('non_existing'), isNull);
    });

    test('ScanProductUseCase executes via repository layer', () async {
      final sampleProd = Product(
        id: 'usecase_prod',
        barcode: '8690000000099',
        name: 'UseCase Product',
        turkishName: 'UseCase Ürünü',
        description: 'Test',
        turkishDescription: 'Test',
        price: 10.0,
        costPrice: 6.0,
        imageUrl: 'https://example.com/test.jpg',
        category: 'Beverages',
        turkishCategory: 'İçecekler',
      );

      await LocalStorageEngine.putProduct(sampleProd);

      final repo = ProductRepositoryImpl();
      final useCase = ScanProductUseCase(repo);

      final result = await useCase.execute('8690000000099');
      expect(result, isNotNull);
      expect(result!.name, 'UseCase Product');
      expect(result.price, 10.0);
    });

    test('CouponRepositoryImpl and ApplyCouponUseCase validate active promo codes', () async {
      final couponRepo = CouponRepositoryImpl();
      final applyCouponUseCase = ApplyCouponUseCase(couponRepo);

      final coupon = Coupon(code: 'SUPER25', discountPercent: 0.25, isActive: true);
      await couponRepo.addCoupon(coupon);

      final found = await applyCouponUseCase.execute('super25');
      expect(found, isNotNull);
      expect(found!.code, 'SUPER25');
      expect(found.discountPercent, 0.25);

      final notFound = await applyCouponUseCase.execute('NONEXISTING');
      expect(notFound, isNull);

      await couponRepo.deleteCoupon('SUPER25');
      final deletedCheck = await couponRepo.getCouponByCode('SUPER25');
      expect(deletedCheck, isNull);
    });

    test('StoreRepositoryImpl and GetStoreInventoryUseCase manage branch stores and caches', () async {
      final storeRepo = StoreRepositoryImpl();
      final getInventoryUseCase = GetStoreInventoryUseCase(storeRepo);

      final testStore = Store(
        id: 'store_bursa',
        name: 'Bursa Nilüfer Şubesi',
        address: 'Nilüfer / Bursa',
        latitude: 40.2100,
        longitude: 28.9800,
      );

      await storeRepo.saveStore(testStore);
      final stores = await storeRepo.getStores();
      expect(stores.any((s) => s.id == 'store_bursa'), isTrue);

      final inv = await getInventoryUseCase.execute('store_bursa');
      expect(inv, isA<Map<String, dynamic>>());
    });

    test('RepositoryLocator provides all 5 Clean Architecture repositories and supports test injection', () {
      expect(RepositoryLocator.productRepository, isNotNull);
      expect(RepositoryLocator.receiptRepository, isNotNull);
      expect(RepositoryLocator.storeRepository, isNotNull);
      expect(RepositoryLocator.couponRepository, isNotNull);
      expect(RepositoryLocator.sharedCartRepository, isNotNull);

      final mockCustomRepo = ProductRepositoryImpl();
      RepositoryLocator.register(productRepo: mockCustomRepo);
      expect(identical(RepositoryLocator.productRepository, mockCustomRepo), isTrue);

      RepositoryLocator.reset();
      expect(identical(RepositoryLocator.productRepository, mockCustomRepo), isFalse);
    });
  });
}
