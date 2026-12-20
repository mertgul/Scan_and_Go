import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_receipt_repository.dart';
import '../../models/receipt.dart';
import '../datasources/local/local_storage_engine.dart';

/// Clean Architecture uyumlu ReceiptRepository implementasyonu.
class ReceiptRepositoryImpl implements IReceiptRepository {
  final FirebaseFirestore? _firestoreInstance;

  ReceiptRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _receiptsCollection => _firestore.collection('receipts');

  @override
  Future<List<Receipt>> getReceipts({String? userId}) async {
    try {
      Query<Map<String, dynamic>> query = _receiptsCollection;
      if (userId != null) {
        query = query.where('userId', isEqualTo: userId);
      }
      final snapshot = await query.get();
      final list = snapshot.docs.map((doc) => Receipt.fromJson(doc.data())).toList();
      list.sort((a, b) => b.date.compareTo(a.date));

      for (var r in list) {
        await LocalStorageEngine.saveReceipt(r);
      }
      return list;
    } catch (e) {
      TelemetryService.logWarning('ReceiptRepository', 'Firestore fişleri çekilemedi, yerel önbellek dönülüyor: $e');
      return LocalStorageEngine.getReceipts(userId: userId);
    }
  }

  @override
  Future<void> saveReceipt(Receipt receipt) async {
    await LocalStorageEngine.saveReceipt(receipt);
    try {
      await _receiptsCollection.doc(receipt.id).set(receipt.toJson());
      TelemetryService.logInfo('ReceiptRepository', 'Fiş başarıyla kaydedildi: ${receipt.id}');
    } catch (e) {
      TelemetryService.logError('ReceiptRepository', 'Fiş Firestore\'a yazılamadı', error: e);
    }
  }

  @override
  Future<void> clearUserHistory({required String userId}) async {
    // Güvenlik: Müşteri fişleri denetim izi niteliğindedir ve Firestore'da yalnızca
    // yönetici tarafından silinebilir (allow delete: if isAdmin()).
    // İstemci yalnızca cihazdaki yerel önbelleği temizler.
    await LocalStorageEngine.clearUserReceipts(userId);
    TelemetryService.logInfo(
      'ReceiptRepository',
      'Kullanıcı ($userId) yerel fiş önbelleği temizlendi (Firestore denetim kayıtları korundu).',
    );
  }

  @override
  Future<Receipt?> getReceiptById(String receiptId) async {
    try {
      final doc = await _receiptsCollection.doc(receiptId).get();
      if (doc.exists && doc.data() != null) {
        return Receipt.fromJson(doc.data()!);
      }
    } catch (e) {
      TelemetryService.logWarning('ReceiptRepository', 'Fiş bulunamadı: $receiptId ($e)');
    }
    return null;
  }
}
