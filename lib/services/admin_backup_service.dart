import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import '../core/logging/telemetry_service.dart';
import '../models/coupon.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/store.dart';
import 'database_service.dart';

/// Geri yükleme (restore) işleminin sonuç özeti.
class BackupRestoreResult {
  final int productsRestored;
  final int couponsRestored;
  final int skipped;
  final int totalProducts;
  final int totalCoupons;

  const BackupRestoreResult({
    required this.productsRestored,
    required this.couponsRestored,
    required this.skipped,
    required this.totalProducts,
    required this.totalCoupons,
  });
}

/// Admin paneli için veri dışa aktarma ve yedekleme servisi.
///
/// - Tam yedek (JSON) oluşturur ve paylaşır.
/// - Ürün / kupon / satış tablolarını CSV olarak paylaşır.
/// - Daha önce alınan JSON yedeğini geri yükler (yalnızca ürün + kupon).
///
/// Mevcut veri akışına dokunmaz; yalnızca [DatabaseService] üzerindeki
/// bellek içi listeleri okur ve geri yüklemede repository katmanını kullanır.
class AdminBackupService {
  static const String backupFormat = 'scan_and_go_backup';
  static const int backupVersion = 1;

  // ---------------------------------------------------------------------------
  // Tam yedek (JSON)
  // ---------------------------------------------------------------------------

  /// Verilen anlık veri kümelerinden standart bir yedek gövdesi üretir.
  static Map<String, dynamic> buildBackupPayload({
    required List<Product> products,
    required List<Coupon> coupons,
    required List<Store> stores,
    required List<Receipt> receipts,
    DateTime? exportedAt,
  }) {
    final now = exportedAt ?? DateTime.now();
    return {
      'app': 'scan_and_go',
      'format': backupFormat,
      'formatVersion': backupVersion,
      'exportedAt': now.toIso8601String(),
      'counts': {
        'products': products.length,
        'coupons': coupons.length,
        'stores': stores.length,
        'receipts': receipts.length,
      },
      'data': {
        'products': products.map((p) => p.toJson()).toList(),
        'coupons': coupons.map((c) => c.toJson()).toList(),
        'stores': stores.map((s) => s.toMap()).toList(),
        'receipts': receipts.map((r) => r.toJson()).toList(),
      },
    };
  }

  /// Yedek gövdesini okunabilir (girintili) JSON metnine çevirir.
  static String encodeBackup(Map<String, dynamic> payload) {
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Tam yedeği oluşturur, paylaşım sayfasını açar.
  static Future<void> shareFullBackup({
    required List<Product> products,
    required List<Coupon> coupons,
    required List<Store> stores,
    required List<Receipt> receipts,
    String? subject,
  }) async {
    final payload = buildBackupPayload(
      products: products,
      coupons: coupons,
      stores: stores,
      receipts: receipts,
    );
    final json = encodeBackup(payload);
    final fileName =
        'scan_and_go_backup_${_timestampSuffix(DateTime.now())}.json';

    await _shareFile(
      fileName: fileName,
      content: json,
      mimeType: 'application/json',
      subject: subject ?? 'Scan & Go Backup',
    );

    TelemetryService.logInfo(
      'AdminBackupService',
      'Tam yedek dışa aktarıldı',
      metadata: {
        'products': products.length,
        'coupons': coupons.length,
        'stores': stores.length,
        'receipts': receipts.length,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // CSV dışa aktarma
  // ---------------------------------------------------------------------------

  static Future<void> shareProductsCsv(List<Product> products) async {
    final csv = buildProductsCsv(products);
    await _shareFile(
      fileName: 'scan_and_go_products_${_timestampSuffix(DateTime.now())}.csv',
      content: '\uFEFF$csv',
      mimeType: 'text/csv',
      subject: 'Scan & Go Products',
    );
    TelemetryService.logInfo(
      'AdminBackupService',
      'Ürünler CSV olarak dışa aktarıldı',
      metadata: {'count': products.length},
    );
  }

  static Future<void> shareCouponsCsv(List<Coupon> coupons) async {
    final csv = buildCouponsCsv(coupons);
    await _shareFile(
      fileName: 'scan_and_go_coupons_${_timestampSuffix(DateTime.now())}.csv',
      content: '\uFEFF$csv',
      mimeType: 'text/csv',
      subject: 'Scan & Go Coupons',
    );
    TelemetryService.logInfo(
      'AdminBackupService',
      'Kuponlar CSV olarak dışa aktarıldı',
      metadata: {'count': coupons.length},
    );
  }

  static Future<void> shareReceiptsCsv(List<Receipt> receipts) async {
    final csv = buildReceiptsCsv(receipts);
    await _shareFile(
      fileName: 'scan_and_go_transactions_${_timestampSuffix(DateTime.now())}.csv',
      content: '\uFEFF$csv',
      mimeType: 'text/csv',
      subject: 'Scan & Go Transactions',
    );
    TelemetryService.logInfo(
      'AdminBackupService',
      'Satışlar CSV olarak dışa aktarıldı',
      metadata: {'count': receipts.length},
    );
  }

  static String buildProductsCsv(List<Product> products) {
    const headers = [
      'id',
      'barcode',
      'name',
      'turkishName',
      'category',
      'turkishCategory',
      'price',
      'costPrice',
      'discountPrice',
      'stockQuantity',
      'unit',
      'isWeighted',
      'requiresAgeCheck',
      'hasSecurityTag',
      'imageUrl',
      'description',
      'turkishDescription',
    ];

    final rows = products.map((p) => <dynamic>[
          p.id,
          p.barcode,
          p.name,
          p.turkishName,
          p.category,
          p.turkishCategory,
          p.price,
          p.costPrice,
          p.discountPrice ?? '',
          p.stockQuantity,
          p.unit,
          p.isWeighted,
          p.requiresAgeCheck,
          p.hasSecurityTag,
          p.imageUrl,
          p.description,
          p.turkishDescription,
        ]);

    return _buildCsv(headers, rows);
  }

  static String buildCouponsCsv(List<Coupon> coupons) {
    const headers = ['code', 'discountPercent', 'isActive'];
    final rows = coupons.map((c) => <dynamic>[
          c.code,
          c.discountPercent,
          c.isActive,
        ]);
    return _buildCsv(headers, rows);
  }

  static String buildReceiptsCsv(List<Receipt> receipts) {
    const headers = [
      'id',
      'date',
      'paymentMethod',
      'subtotal',
      'savings',
      'tax',
      'totalAmount',
      'userId',
      'storeId',
      'auditStatus',
      'itemCount',
    ];

    final rows = receipts.map((r) => <dynamic>[
          r.id,
          r.date.toIso8601String(),
          r.paymentMethod,
          r.subtotal,
          r.savings,
          r.tax,
          r.totalAmount,
          r.userId ?? '',
          r.storeId ?? '',
          r.auditStatus,
          r.items.length,
        ]);

    return _buildCsv(headers, rows);
  }

  // ---------------------------------------------------------------------------
  // Geri yükleme (restore)
  // ---------------------------------------------------------------------------

  /// JSON yedeğinden ürünleri ve kuponları geri yükler.
  ///
  /// Güvenlik notu: Finansal kayıtlar (fişler) bilinçli olarak geri
  /// yüklenmez. Aynı ID/koda sahip kayıtlar üzerine yazılır.
  static Future<BackupRestoreResult> restoreFromJson(String rawJson) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (e) {
      throw FormatException('Geçersiz JSON: $e');
    }

    if (decoded is! Map) {
      throw const FormatException('Yedek JSON kökü bir nesne olmalıdır.');
    }

    final root = Map<String, dynamic>.from(decoded);

    // Format doğrulaması (opsiyonel alan, eski/manuel yedekler için esneklik).
    final format = root['format'];
    if (format != null && format != backupFormat) {
      throw FormatException('Desteklenmeyen yedek formatı: $format');
    }

    final Map<String, dynamic> data;
    if (root['data'] is Map) {
      data = Map<String, dynamic>.from(root['data'] as Map);
    } else {
      data = root;
    }

    final productsRaw = data['products'];
    final couponsRaw = data['coupons'];

    if (productsRaw is! List && couponsRaw is! List) {
      throw const FormatException(
        'Yedek içinde geri yüklenecek ürün veya kupon bulunamadı.',
      );
    }

    int productsRestored = 0;
    int couponsRestored = 0;
    int skipped = 0;

    if (productsRaw is List) {
      for (final item in productsRaw) {
        try {
          final product = Product.fromJson(Map<String, dynamic>.from(item as Map));
          await DatabaseService.updateProduct(product);
          productsRestored++;
        } catch (_) {
          skipped++;
        }
      }
    }

    if (couponsRaw is List) {
      for (final item in couponsRaw) {
        try {
          final coupon = Coupon.fromJson(Map<String, dynamic>.from(item as Map));
          await DatabaseService.addCoupon(coupon);
          couponsRestored++;
        } catch (_) {
          skipped++;
        }
      }
    }

    TelemetryService.logInfo(
      'AdminBackupService',
      'Yedekten geri yükleme tamamlandı',
      metadata: {
        'productsRestored': productsRestored,
        'couponsRestored': couponsRestored,
        'skipped': skipped,
      },
    );

    return BackupRestoreResult(
      productsRestored: productsRestored,
      couponsRestored: couponsRestored,
      skipped: skipped,
      totalProducts: productsRaw is List ? productsRaw.length : 0,
      totalCoupons: couponsRaw is List ? couponsRaw.length : 0,
    );
  }

  // ---------------------------------------------------------------------------
  // Yardımcılar
  // ---------------------------------------------------------------------------

  static String _buildCsv(List<String> headers, Iterable<List<dynamic>> rows) {
    final buffer = StringBuffer();
    buffer.writeln(headers.map(_csvEscape).join(','));
    for (final row in rows) {
      buffer.writeln(row.map(_csvEscape).join(','));
    }
    return buffer.toString();
  }

  static String _csvEscape(dynamic value) {
    final text = (value ?? '').toString().replaceAll('"', '""');
    return '"$text"';
  }

  static Future<void> _shareFile({
    required String fileName,
    required String content,
    required String mimeType,
    String? subject,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final file = XFile.fromData(bytes, name: fileName, mimeType: mimeType);
    await Share.shareXFiles([file], subject: subject);
  }

  static String _timestampSuffix(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}${two(date.month)}${two(date.day)}'
        '_${two(date.hour)}${two(date.minute)}${two(date.second)}';
  }
}
