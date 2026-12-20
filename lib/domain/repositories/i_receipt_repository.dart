import '../../models/receipt.dart';

/// Alışveriş fişleri ve geçmiş yönetimi için Domain katmanı soyut kontratı
abstract class IReceiptRepository {
  /// Kullanıcıya ait fişleri listeler.
  Future<List<Receipt>> getReceipts({String? userId});

  /// Yeni fiş kaydeder (hem yerel hem uzaktaki veritabanına).
  Future<void> saveReceipt(Receipt receipt);

  /// Sadece aktif kullanıcıya ait fiş geçmişini temizler (diğer müşterilerin verilerine dokunmaz).
  Future<void> clearUserHistory({required String userId});

  /// Fiş ID'sine göre tekil fiş detayını getirir.
  Future<Receipt?> getReceiptById(String receiptId);
}
