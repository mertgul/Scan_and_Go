import 'dart:math';
import '../models/cart_item.dart';
import '../models/receipt.dart';
import 'weighing_barcode_parser.dart';

enum SmartScaleStatus {
  approved,
  overweightDiscrepancy,
  underweightDiscrepancy,
}

class WeightVerificationResult {
  final SmartScaleStatus status;
  final double expectedWeightGrams;
  final double physicalWeightGrams;
  final double discrepancyGrams;
  final double tolerancePercentage;
  final String message;

  const WeightVerificationResult({
    required this.status,
    required this.expectedWeightGrams,
    required this.physicalWeightGrams,
    required this.discrepancyGrams,
    required this.tolerancePercentage,
    required this.message,
  });

  bool get isPassed => status == SmartScaleStatus.approved;
  double get discrepancyPercentage => expectedWeightGrams > 0 
      ? (discrepancyGrams.abs() / expectedWeightGrams) * 100.0 
      : 0.0;
}

class BasketWeightAnalysis {
  final double totalExpectedWeightGrams;
  final double weighedProductsWeightGrams;
  final double packagedProductsWeightGrams;
  final int totalItemCount;
  final List<ItemWeightDetail> itemWeights;

  const BasketWeightAnalysis({
    required this.totalExpectedWeightGrams,
    required this.weighedProductsWeightGrams,
    required this.packagedProductsWeightGrams,
    required this.totalItemCount,
    required this.itemWeights,
  });

  double get totalExpectedWeightKg => totalExpectedWeightGrams / 1000.0;
}

class ItemWeightDetail {
  final String productName;
  final String barcode;
  final int quantity;
  final double unitWeightGrams;
  final double totalWeightGrams;
  final bool isWeighedPlu;

  const ItemWeightDetail({
    required this.productName,
    required this.barcode,
    required this.quantity,
    required this.unitWeightGrams,
    required this.totalWeightGrams,
    required this.isWeighedPlu,
  });
}

/// Perakende turnike öncesi Akıllı Kontrol Noktası / Tartı İstasyonu
/// ve Bluetooth IoT Akıllı Terazi doğrulama servisi.
/// Sepetin tahmini toplam ağırlığı ile fiziksel tartım değerini
/// ±%5 endüstri standardı toleransla denetler.
class SmartScaleService {
  static const double defaultTolerancePercent = 5.0; // ±%5 tolerans
  static const double defaultBagTareBufferGrams = 25.0; // Poşet/sepet dara toleransı
  static const double defaultPackagedItemWeightGrams = 250.0; // Standart ambalajlı ürün tahmini

  /// Sepetteki ürünlerin tahmini ve kesin gramajlarını analiz eder.
  static BasketWeightAnalysis analyzeBasketWeight(List<CartItem> items) {
    double weighedTotal = 0.0;
    double packagedTotal = 0.0;
    int totalCount = 0;
    final List<ItemWeightDetail> details = [];

    for (final item in items) {
      final product = item.product;
      final qty = item.quantity;
      totalCount += qty;

      double unitGrams = 0.0;
      bool isWeighed = false;

      // 1. EAN-13 Terazi barkodu çözümlemesi (Manav / Kasap / Şarküteri)
      if (product.weightGrams != null && product.weightGrams! > 0) {
        unitGrams = product.weightGrams!.toDouble();
        isWeighed = true;
      } else if (WeighingBarcodeParser.isWeighingBarcode(product.barcode)) {
        final prefix = product.barcode.substring(0, 2);
        final rawValue = int.tryParse(product.barcode.substring(7, 12)) ?? 0;
        if (prefix == '29') {
          // Fiyat gömülü (29): kg fiyatı üzerinden gramaj hesaplama
          if (product.price > 0) {
            final itemPrice = rawValue / 100.0;
            unitGrams = (itemPrice / product.price) * 1000.0;
          } else {
            unitGrams = 500.0;
          }
        } else {
          // Gramaj gömülü (27 / 28): doğrudan gram cinsinden değer
          unitGrams = rawValue.toDouble();
        }
        isWeighed = true;
      } else if (product.isWeighted) {
        // Terazi ürünü ancak sabit gramaj
        unitGrams = 500.0;
        isWeighed = true;
      } else {
        // Standart paketli ürün gramaj tahmini
        unitGrams = _estimatePackagedItemWeight(product.category);
      }

      final itemTotalGrams = unitGrams * qty;
      if (isWeighed) {
        weighedTotal += itemTotalGrams;
      } else {
        packagedTotal += itemTotalGrams;
      }

      details.add(ItemWeightDetail(
        productName: product.turkishName.isNotEmpty ? product.turkishName : product.name,
        barcode: product.barcode,
        quantity: qty,
        unitWeightGrams: unitGrams,
        totalWeightGrams: itemTotalGrams,
        isWeighedPlu: isWeighed,
      ));
    }

    return BasketWeightAnalysis(
      totalExpectedWeightGrams: weighedTotal + packagedTotal,
      weighedProductsWeightGrams: weighedTotal,
      packagedProductsWeightGrams: packagedTotal,
      totalItemCount: totalCount,
      itemWeights: details,
    );
  }

  /// Fişteki ürünlerin toplam ağırlığını analiz eder.
  static BasketWeightAnalysis analyzeReceiptWeight(Receipt receipt) {
    return analyzeBasketWeight(receipt.items);
  }

  /// Fiziksel terazi okuması ile beklenen sepet ağırlığını karşılaştırır.
  static WeightVerificationResult verifyWeight({
    required double expectedWeightGrams,
    required double physicalWeightGrams,
    double tolerancePercent = defaultTolerancePercent,
    double tareBufferGrams = defaultBagTareBufferGrams,
  }) {
    if (expectedWeightGrams <= 0) {
      return WeightVerificationResult(
        status: SmartScaleStatus.approved,
        expectedWeightGrams: expectedWeightGrams,
        physicalWeightGrams: physicalWeightGrams,
        discrepancyGrams: 0.0,
        tolerancePercentage: tolerancePercent,
        message: 'Boş sepet doğrulaması tamamlandı.',
      );
    }

    final allowedDelta = (expectedWeightGrams * (tolerancePercent / 100.0)) + tareBufferGrams;
    final minAllowed = max(0.0, expectedWeightGrams - allowedDelta);
    final maxAllowed = expectedWeightGrams + allowedDelta;
    final discrepancy = physicalWeightGrams - expectedWeightGrams;

    if (physicalWeightGrams > maxAllowed) {
      final excess = discrepancy.round();
      return WeightVerificationResult(
        status: SmartScaleStatus.overweightDiscrepancy,
        expectedWeightGrams: expectedWeightGrams,
        physicalWeightGrams: physicalWeightGrams,
        discrepancyGrams: discrepancy,
        tolerancePercentage: tolerancePercent,
        message: 'Ağırlık fazlalığı tespit edildi (+${excess}g). Sepette taranmamış ürün olabilir!',
      );
    } else if (physicalWeightGrams < minAllowed) {
      final missing = discrepancy.abs().round();
      return WeightVerificationResult(
        status: SmartScaleStatus.underweightDiscrepancy,
        expectedWeightGrams: expectedWeightGrams,
        physicalWeightGrams: physicalWeightGrams,
        discrepancyGrams: discrepancy,
        tolerancePercentage: tolerancePercent,
        message: 'Ağırlık eksikliği tespit edildi (-${missing}g). Sepette eksik veya farklı gramajlı ürün var!',
      );
    }

    return WeightVerificationResult(
      status: SmartScaleStatus.approved,
      expectedWeightGrams: expectedWeightGrams,
      physicalWeightGrams: physicalWeightGrams,
      discrepancyGrams: discrepancy,
      tolerancePercentage: tolerancePercent,
      message: 'Ağırlık doğrulaması onaylandı (±%${tolerancePercent.toInt()} tolerans dahilinde).',
    );
  }

  /// Bluetooth Low Energy (BLE) Akıllı Terazi okumasını simüle eder (IoT Test Kancası)
  static double simulateBleScaleReading(
    double expectedWeightGrams, {
    bool injectOverweightDiscrepancy = false,
    bool injectUnderweightDiscrepancy = false,
    double noiseGrams = 8.0,
  }) {
    if (injectOverweightDiscrepancy) {
      return expectedWeightGrams + 650.0; // 650g taranmamış et/meyve simülasyonu
    }
    if (injectUnderweightDiscrepancy) {
      return max(50.0, expectedWeightGrams - 500.0);
    }
    // ±10 gram doğal tolerans salınımı
    final randomOffset = (Random().nextDouble() * 2 - 1) * noiseGrams;
    return max(10.0, (expectedWeightGrams + randomOffset).roundToDouble());
  }

  static double _estimatePackagedItemWeight(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('beverage') || cat.contains('içecek') || cat.contains('su')) {
      return 1000.0; // 1 Litre sıvı ~ 1000g
    } else if (cat.contains('dairy') || cat.contains('süt') || cat.contains('yoğurt')) {
      return 600.0;
    } else if (cat.contains('bakery') || cat.contains('fırın') || cat.contains('ekmek')) {
      return 350.0;
    } else if (cat.contains('snacks') || cat.contains('atıştırmalık') || cat.contains('çikolata')) {
      return 120.0;
    } else if (cat.contains('cleaning') || cat.contains('deterjan')) {
      return 1500.0;
    }
    return defaultPackagedItemWeightGrams;
  }
}
