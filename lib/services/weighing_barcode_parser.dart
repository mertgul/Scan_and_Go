import '../models/product.dart';

/// GS1 / EAN-13 Terazi ve Değişken Ağırlıklı Barkod Çözümleyici Sonuç Modeli
class WeighingBarcodeResult {
  final String rawBarcode;
  final String prefix;
  final String itemPluCode;
  final int weightGrams;
  final double weightKg;
  final double calculatedPrice;
  final Product product;
  final bool isPriceEmbedded;

  WeighingBarcodeResult({
    required this.rawBarcode,
    required this.prefix,
    required this.itemPluCode,
    required this.weightGrams,
    required this.weightKg,
    required this.calculatedPrice,
    required this.product,
    this.isPriceEmbedded = false,
  });
}

/// Marketlerdeki terazi ve şarküteri tartım sistemlerinden (GS1 / EAN-13)
/// üretilen 20-29 önekli dinamik gramajlı ve fiyatlı barkodları ayrıştıran servis.
class WeighingBarcodeParser {
  /// Desteklenen terazi önekleri (GS1 Standartları gereği 20-29 arası mağaza içi değişken barkodlara ayrılmıştır)
  static const List<String> supportedPrefixes = ['27', '28', '29', '20', '21', '22', '23', '24', '25', '26'];

  /// Verilen barkodun terazi/tartılı ürün formatında olup olmadığını kontrol eder.
  static bool isWeighingBarcode(String barcode) {
    final clean = barcode.trim();
    if (clean.length != 13 || !RegExp(r'^\d{13}$').hasMatch(clean)) {
      return false;
    }
    final prefix = clean.substring(0, 2);
    return supportedPrefixes.contains(prefix);
  }

  /// EAN-13 standart Check Digit (Kontrol Hanesi) doğrulaması yapar (Modulo 10).
  static bool validateEan13Checksum(String barcode) {
    if (barcode.length != 13 || !RegExp(r'^\d{13}$').hasMatch(barcode)) {
      return false;
    }

    int sum = 0;
    for (int i = 0; i < 12; i++) {
      int digit = int.parse(barcode[i]);
      sum += (i % 2 == 0) ? digit * 1 : digit * 3;
    }

    int calculatedCheckDigit = (10 - (sum % 10)) % 10;
    int actualCheckDigit = int.parse(barcode[12]);
    return calculatedCheckDigit == actualCheckDigit;
  }

  /// 12 haneli veri için geçerli EAN-13 Check Digit (13. hane) hesaplar.
  static int calculateCheckDigit(String twelveDigits) {
    if (twelveDigits.length != 12) return 0;
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      int digit = int.parse(twelveDigits[i]);
      sum += (i % 2 == 0) ? digit * 1 : digit * 3;
    }
    return (10 - (sum % 10)) % 10;
  }

  /// Test veya simülasyon amaçlı dinamik terazi barkodu üretir.
  /// Örnek: prefix: "27", pluCode: "00001", weightGrams: 750 -> "2700001007504"
  static String generateWeighingBarcode({
    String prefix = '27',
    required String pluCode,
    required int weightGrams,
  }) {
    final formattedPlu = pluCode.padLeft(5, '0');
    final formattedWeight = weightGrams.toString().padLeft(5, '0');
    final twelveDigits = '$prefix$formattedPlu$formattedWeight';
    final checkDigit = calculateCheckDigit(twelveDigits);
    return '$twelveDigits$checkDigit';
  }

  /// Barkodu çözümler ve ürün listesinden temel ürünü bularak tartılı ürün nesnesi oluşturur.
  static WeighingBarcodeResult? parse(
    String barcode, {
    required List<Product> availableProducts,
  }) {
    if (!isWeighingBarcode(barcode)) return null;

    final prefix = barcode.substring(0, 2);
    final pluCode = barcode.substring(2, 7); // 5 haneli ürün kodu (örn: 00001)
    final valuePart = barcode.substring(7, 12); // 5 haneli gramaj veya fiyat (örn: 00750)
    final int rawValue = int.tryParse(valuePart) ?? 0;

    if (rawValue <= 0) return null;

    // Temel ürünü ara:
    // 1. itemPluCode eşleşmesi
    // 2. id eşleşmesi (örn: 'apple' veya '1')
    // 3. barkod eşleşmesi (örn: '2700001000000' veya '9990000000001')
    Product? baseProduct;
    for (var p in availableProducts) {
      if (p.itemPluCode != null && p.itemPluCode == pluCode) {
        baseProduct = p;
        break;
      }
      if (p.barcode.startsWith(prefix + pluCode) || p.barcode.endsWith(pluCode)) {
        baseProduct = p;
        break;
      }
      // Özel meyve-sebze varsayılan ID eşleştirmeleri
      if (pluCode == '00001' && (p.id == 'apple' || p.turkishName.toLowerCase().contains('elma'))) {
        baseProduct = p;
        break;
      } else if (pluCode == '00002' && (p.id == 'tomato' || p.turkishName.toLowerCase().contains('domates'))) {
        baseProduct = p;
        break;
      } else if (pluCode == '00003' && (p.id == 'cucumber' || p.turkishName.toLowerCase().contains('salatalık'))) {
        baseProduct = p;
        break;
      } else if (pluCode == '00004' && (p.id == 'banana' || p.turkishName.toLowerCase().contains('muz'))) {
        baseProduct = p;
        break;
      } else if (pluCode == '00005' && (p.id == 'simit' || p.turkishName.toLowerCase().contains('simit'))) {
        baseProduct = p;
        break;
      }
    }

    // Eğer temel ürün katalogda bulunamazsa (27/28/29 dahil tüm öneklerde)
    // sahte veya tanımsız PLU fiyatlandırmasına izin verme.
    if (baseProduct == null) return null;
    if (prefix == '29' && !validateEan13Checksum(barcode)) return null;

    int weightGrams;
    double weightKg;
    double calculatedPrice;
    bool isPriceEmbedded = false;

    // Önek 29 genellikle fiyat gömülü barkoddur (Değer = Kuruş cinsinden fiyat)
    if (prefix == '29') {
      isPriceEmbedded = true;
      calculatedPrice = double.parse((rawValue / 100.0).toStringAsFixed(2));
      // Güvenlik doğrulaması: 0.50 TL altı manipülatif veya sahte barkod sayılır
      if (calculatedPrice < 0.50) return null;

      final unitPricePerKg = baseProduct.effectivePrice > 0 ? baseProduct.effectivePrice : 50.0;
      // YÜKSEK-04: Katalog birim fiyatına göre beklenen ağırlığı hesapla ve makul sınırları doğrula;
      // ayrıca resolvedProduct üzerinde hasSecurityTag=true ile fiziksel tartı denetimini zorunlu kıl.
      final exactWeightKg = calculatedPrice / unitPricePerKg;
      weightGrams = (exactWeightKg * 1000).round();
      weightKg = double.parse(exactWeightKg.toStringAsFixed(3));

      // Makul ağırlık sınırları (10 gram ile 35 kg arası)
      if (weightGrams < 10 || weightGrams > 35000) return null;
      // Barkod fiyatı katalog bazlı minimum (10g) tutarın altındaysa reddet
      final double minCatalogPriceFor10g = unitPricePerKg * 0.01;
      if (calculatedPrice < minCatalogPriceFor10g) return null;
    } else {
      // Önek 27, 28, 20-26 standart gramaj gömülü barkoddur (Değer = Gram)
      weightGrams = rawValue;
      weightKg = double.parse((weightGrams / 1000.0).toStringAsFixed(3));
      final unitPricePerKg = baseProduct.effectivePrice;
      calculatedPrice = double.parse((unitPricePerKg * weightKg).toStringAsFixed(2));
    }

    // Dinamik tartılı ürün kopyası
    final resolvedProduct = Product(
      id: '${baseProduct.id}_$weightGrams' 'g_$barcode',
      barcode: barcode,
      name: '${baseProduct.name} (${weightKg.toStringAsFixed(3)} kg)',
      turkishName: '${baseProduct.turkishName} (${weightKg.toStringAsFixed(3)} kg)',
      description: '${baseProduct.description} [${weightGrams}g - ${(baseProduct.effectivePrice).toStringAsFixed(2)} TL/kg]',
      turkishDescription: '${baseProduct.turkishDescription} [$weightGrams gr - ${(baseProduct.effectivePrice).toStringAsFixed(2)} TL/kg]',
      price: calculatedPrice,
      costPrice: double.parse((baseProduct.costPrice * weightKg).toStringAsFixed(2)),
      imageUrl: baseProduct.imageUrl,
      category: baseProduct.category,
      turkishCategory: baseProduct.turkishCategory,
      stockQuantity: 999, // Terazi ürünü için dinamik stok
      aisleX: baseProduct.aisleX,
      aisleY: baseProduct.aisleY,
      requiresAgeCheck: baseProduct.requiresAgeCheck,
      // 29 önekli fiyat gömülü barkodlarda fiziksel terazi / çıkış denetimi zorunludur
      hasSecurityTag: isPriceEmbedded ? true : baseProduct.hasSecurityTag,
      isWeighted: true,
      unit: 'kg',
      weightGrams: weightGrams,
      itemPluCode: pluCode,
    );

    return WeighingBarcodeResult(
      rawBarcode: barcode,
      prefix: prefix,
      itemPluCode: pluCode,
      weightGrams: weightGrams,
      weightKg: weightKg,
      calculatedPrice: calculatedPrice,
      product: resolvedProduct,
      isPriceEmbedded: isPriceEmbedded,
    );
  }
}
