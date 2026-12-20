import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/models/cart_item.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/models/receipt.dart';
import 'package:scan_and_go/services/smart_scale_service.dart';
import 'package:scan_and_go/core/utils/app_haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SmartScaleService - IoT Akıllı Terazi & Tartı İstasyonu Doğrulaması (Section 2.5)', () {
    final standardProduct = Product(
      id: 'prod_milk',
      barcode: '8690123456789',
      name: 'Whole Milk 1L',
      turkishName: 'Tam Yağlı Süt 1L',
      description: 'Fresh cow milk',
      turkishDescription: 'Taze inek sütü',
      price: 35.0,
      costPrice: 25.0,
      imageUrl: 'https://images.unsplash.com/photo-1550583724-b2692b85b150',
      stockQuantity: 10,
      category: 'Dairy',
      turkishCategory: 'Süt',
    );

    // EAN-13 Terazi barkodu: 2700001007504 -> 750 gram domates
    final weighedTomato = Product(
      id: 'prod_tomato_750g',
      barcode: '2700001007504',
      name: 'Fresh Tomato (0.750 kg)',
      turkishName: 'Salkım Domates (0.750 kg)',
      description: 'Organic field tomatoes',
      turkishDescription: 'Organik tarla domatesi',
      price: 37.5,
      costPrice: 20.0,
      imageUrl: 'https://images.unsplash.com/photo-1546470427-e26264be0b11',
      stockQuantity: 50,
      category: 'Produce',
      turkishCategory: 'Manav',
      isWeighted: true,
    );

    test('analyzeBasketWeight accurately calculates weighed PLU and packaged items', () {
      final items = [
        CartItem(product: standardProduct, quantity: 2), // 2 x 600g = 1200g
        CartItem(product: weighedTomato, quantity: 1),    // 1 x 750g = 750g
      ];

      final analysis = SmartScaleService.analyzeBasketWeight(items);

      expect(analysis.totalItemCount, 3);
      expect(analysis.weighedProductsWeightGrams, 750.0);
      expect(analysis.packagedProductsWeightGrams, 1200.0);
      expect(analysis.totalExpectedWeightGrams, 1950.0);
      expect(analysis.totalExpectedWeightKg, 1.95);
      expect(analysis.itemWeights.length, 2);
    });

    test('verifyWeight passes when reading is within ±5% tolerance (plus bag tare buffer)', () {
      const expectedGrams = 2000.0;
      // 2000g * 5% = 100g delta + 25g buffer = 125g tolerance window (1875g - 2125g)
      
      // Tam eşleşme
      final resultExact = SmartScaleService.verifyWeight(
        expectedWeightGrams: expectedGrams,
        physicalWeightGrams: 2000.0,
      );
      expect(resultExact.isPassed, isTrue);
      expect(resultExact.status, SmartScaleStatus.approved);

      // +50 gram fazlalık (tolerans dahilinde)
      final resultSlightlyOver = SmartScaleService.verifyWeight(
        expectedWeightGrams: expectedGrams,
        physicalWeightGrams: 2050.0,
      );
      expect(resultSlightlyOver.isPassed, isTrue);
      expect(resultSlightlyOver.status, SmartScaleStatus.approved);

      // -60 gram eksiklik (tolerans dahilinde)
      final resultSlightlyUnder = SmartScaleService.verifyWeight(
        expectedWeightGrams: expectedGrams,
        physicalWeightGrams: 1940.0,
      );
      expect(resultSlightlyUnder.isPassed, isTrue);
      expect(resultSlightlyUnder.status, SmartScaleStatus.approved);
    });

    test('verifyWeight rejects overweight basket (Fraud / Unscanned item detection)', () {
      const expectedGrams = 1500.0;
      // İzin verilen üst sınır: 1500 + 75 + 25 = 1600g. Tartılan: 1900g (+400g fazla et/çikolata)
      final result = SmartScaleService.verifyWeight(
        expectedWeightGrams: expectedGrams,
        physicalWeightGrams: 1900.0,
      );

      expect(result.isPassed, isFalse);
      expect(result.status, SmartScaleStatus.overweightDiscrepancy);
      expect(result.discrepancyGrams, 400.0);
      expect(result.message, contains('Ağırlık fazlalığı tespit edildi'));
    });

    test('verifyWeight rejects underweight basket (Missing item / False barcode substitution)', () {
      const expectedGrams = 2500.0;
      // İzin verilen alt sınır: 2500 - 125 - 25 = 2350g. Tartılan: 1800g
      final result = SmartScaleService.verifyWeight(
        expectedWeightGrams: expectedGrams,
        physicalWeightGrams: 1800.0,
      );

      expect(result.isPassed, isFalse);
      expect(result.status, SmartScaleStatus.underweightDiscrepancy);
      expect(result.discrepancyGrams, -700.0);
      expect(result.message, contains('Ağırlık eksikliği tespit edildi'));
    });

    test('simulateBleScaleReading generates realistic simulated scale measurements', () {
      const expected = 1000.0;
      final readingNormal = SmartScaleService.simulateBleScaleReading(expected);
      expect((readingNormal - expected).abs(), lessThan(20.0));

      final readingOver = SmartScaleService.simulateBleScaleReading(expected, injectOverweightDiscrepancy: true);
      expect(readingOver, greaterThan(1500.0));
    });

    test('analyzeReceiptWeight parses Receipt object without errors', () {
      final receipt = Receipt(
        id: 'SG-TEST-SCALE-001',
        date: DateTime.now(),
        items: [
          CartItem(product: standardProduct, quantity: 1),
          CartItem(product: weighedTomato, quantity: 2),
        ],
        subtotal: 110.0,
        tax: 11.0,
        savings: 0.0,
        totalAmount: 121.0,
        paymentMethod: 'Kredi Kartı',
        qrData: 'VERIFIED_EXIT|SG-TEST-SCALE-001|1789000000|nc_test|sig_test',
        userId: 'user_test',
      );

      final analysis = SmartScaleService.analyzeReceiptWeight(receipt);
      expect(analysis.totalItemCount, 3);
      expect(analysis.totalExpectedWeightGrams, greaterThan(1500.0));
    });
  });

  group('AppHaptics - Product Type Dynamic Tactile Feedback (Section 4.3)', () {
    test('AppHaptics executes methods safely across test environments', () async {
      await expectLater(AppHaptics.heavyProductScan(), completes);
      await expectLater(AppHaptics.scanForProductType(isWeighted: false, isRestricted: false), completes);
      await expectLater(AppHaptics.scanForProductType(isWeighted: true, isRestricted: false), completes);
      await expectLater(AppHaptics.scanForProductType(isWeighted: false, isRestricted: true), completes);
    });
  });
}
