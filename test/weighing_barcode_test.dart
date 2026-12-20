import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/services/weighing_barcode_parser.dart';

void main() {
  group('WeighingBarcodeParser Tests', () {
    final sampleApple = Product(
      id: 'apple',
      barcode: '2700001000003',
      name: 'Amasya Apple',
      turkishName: 'Amasya Elması',
      description: 'Crispy apples',
      turkishDescription: 'Çıtır elma',
      price: 40.0, // 40 TL/kg
      costPrice: 24.0,
      imageUrl: 'https://example.com/apple.jpg',
      category: 'Produce',
      turkishCategory: 'Manav',
      isWeighted: true,
      unit: 'kg',
      itemPluCode: '00001',
    );

    final sampleTomato = Product(
      id: 'tomato',
      barcode: '2700002000000',
      name: 'Bunch Tomato',
      turkishName: 'Salkım Domates',
      description: 'Fresh tomatoes',
      turkishDescription: 'Salkım domates',
      price: 50.0, // 50 TL/kg
      costPrice: 30.0,
      imageUrl: 'https://example.com/tomato.jpg',
      category: 'Produce',
      turkishCategory: 'Manav',
      isWeighted: true,
      unit: 'kg',
      itemPluCode: '00002',
    );

    final products = [sampleApple, sampleTomato];

    test('Identifies GS1 / EAN-13 scale barcodes correctly', () {
      expect(WeighingBarcodeParser.isWeighingBarcode('2700001007504'), isTrue);
      expect(WeighingBarcodeParser.isWeighingBarcode('2900001045502'), isTrue);
      expect(WeighingBarcodeParser.isWeighingBarcode('2800002012005'), isTrue);
      expect(WeighingBarcodeParser.isWeighingBarcode('8690637504625'), isFalse); // Normal product
      expect(WeighingBarcodeParser.isWeighingBarcode('123'), isFalse);
    });

    test('Validates EAN-13 Checksum accurately', () {
      // 27 00001 00750 -> check digit calculation
      final checkDigit = WeighingBarcodeParser.calculateCheckDigit('270000100750');
      final fullBarcode = '270000100750$checkDigit';
      expect(WeighingBarcodeParser.validateEan13Checksum(fullBarcode), isTrue);
    });

    test('Generates valid scale barcodes for testing', () {
      final barcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '27',
        pluCode: '00001',
        weightGrams: 750,
      );
      expect(barcode.length, 13);
      expect(barcode.startsWith('270000100750'), isTrue);
      expect(WeighingBarcodeParser.validateEan13Checksum(barcode), isTrue);
    });

    test('Parses weight-based barcode (27 prefix) and computes correct price', () {
      // 750 grams of Apple (40 TL/kg) -> Expected: 0.75 kg * 40.0 = 30.00 TL
      final barcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '27',
        pluCode: '00001',
        weightGrams: 750,
      );

      final result = WeighingBarcodeParser.parse(barcode, availableProducts: products);
      expect(result, isNotNull);
      expect(result!.weightGrams, 750);
      expect(result.weightKg, 0.75);
      expect(result.calculatedPrice, 30.00);
      expect(result.product.price, 30.00);
      expect(result.product.isWeighted, isTrue);
      expect(result.product.turkishName, contains('0.750 kg'));
    });

    test('Parses 1.25 kg of Tomato (50 TL/kg) correctly', () {
      // 1250 grams of Tomato (50 TL/kg) -> Expected: 1.25 kg * 50.0 = 62.50 TL
      final barcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '27',
        pluCode: '00002',
        weightGrams: 1250,
      );

      final result = WeighingBarcodeParser.parse(barcode, availableProducts: products);
      expect(result, isNotNull);
      expect(result!.weightGrams, 1250);
      expect(result.weightKg, 1.25);
      expect(result.calculatedPrice, 62.50);
      expect(result.product.price, 62.50);
    });

    test('Parses price-embedded barcode (29 prefix) correctly', () {
      // 29 prefix with 45.50 TL embedded price
      final barcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '29',
        pluCode: '00001',
        weightGrams: 4550, // 45.50 TL
      );

      final result = WeighingBarcodeParser.parse(barcode, availableProducts: products);
      expect(result, isNotNull);
      expect(result!.isPriceEmbedded, isTrue);
      expect(result.calculatedPrice, 45.50);
      expect(result.product.price, 45.50);
      expect(result.product.hasSecurityTag, isTrue);
      expect(result.product.weightGrams, 1138);
    });

    test('Rejects 29-prefix barcode with invalid EAN-13 checksum or unknown PLU', () {
      final validBarcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '29',
        pluCode: '00001',
        weightGrams: 4550,
      );
      // Son haneyi (check digit) boz
      final badDigit = ((int.parse(validBarcode[12]) + 1) % 10).toString();
      final badChecksumBarcode = '${validBarcode.substring(0, 12)}$badDigit';
      expect(WeighingBarcodeParser.parse(badChecksumBarcode, availableProducts: products), isNull);

      // Katalogda olmayan PLU (99999) - 29 ve 27/28 öneklerinde reddedilmelidir
      final unknownPluPriceBarcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '29',
        pluCode: '99999',
        weightGrams: 4550,
      );
      expect(WeighingBarcodeParser.parse(unknownPluPriceBarcode, availableProducts: products), isNull);

      final unknownPluWeightBarcode = WeighingBarcodeParser.generateWeighingBarcode(
        prefix: '27',
        pluCode: '99999',
        weightGrams: 500,
      );
      expect(WeighingBarcodeParser.parse(unknownPluWeightBarcode, availableProducts: products), isNull);
    });
  });
}
