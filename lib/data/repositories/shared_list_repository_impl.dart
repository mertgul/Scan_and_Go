import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_shared_list_repository.dart';

/// Clean Architecture uyumlu SharedListRepository implementasyonu.
/// Ortak alışveriş listelerini ve üye bazlı gerçek zamanlı güncellemeleri yönetir.
class SharedListRepositoryImpl implements ISharedListRepository {
  final FirebaseFirestore? _firestoreInstance;

  SharedListRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _listsCollection =>
      _firestore.collection('shared_lists');

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamSharedList(String listId) {
    return _listsCollection.doc(listId).snapshots();
  }

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>?> findListByCode(String code) async {
    try {
      final query = await _listsCollection
          .where('code', isEqualTo: code.trim().toUpperCase())
          .where('status', isEqualTo: 'active')
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return query.docs.first;
      }
    } catch (e) {
      TelemetryService.logWarning('SharedListRepository', 'Ortak liste kodla aranamadı ($code): $e');
    }
    return null;
  }

  @override
  Future<void> createSharedList(String listId, Map<String, dynamic> listData) async {
    try {
      await _listsCollection.doc(listId).set(listData);
      TelemetryService.logInfo('SharedListRepository', 'Yeni ortak liste oluşturuldu: $listId');
    } catch (e) {
      TelemetryService.logError('SharedListRepository', 'Ortak liste oluşturulamadı', error: e);
      rethrow;
    }
  }

  @override
  Future<void> addMember(String listId, Map<String, dynamic> memberData) async {
    try {
      await _listsCollection.doc(listId).update({
        'members': FieldValue.arrayUnion([memberData]),
        'memberIds': FieldValue.arrayUnion([memberData['uid']]),
      });
      TelemetryService.logInfo('SharedListRepository', 'Listeye üye eklendi ($listId): ${memberData['name']}');
    } catch (e) {
      TelemetryService.logError('SharedListRepository', 'Üye eklenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateItems(String listId, List<Map<String, dynamic>> itemsJson) async {
    try {
      await _listsCollection.doc(listId).update({
        'items': itemsJson,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      TelemetryService.logError('SharedListRepository', 'Liste ürünleri güncellenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateStatus(String listId, String status) async {
    try {
      await _listsCollection.doc(listId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      TelemetryService.logError('SharedListRepository', 'Liste durumu güncellenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> leaveList(String listId, String uid) async {
    try {
      final docRef = _listsCollection.doc(listId);
      final doc = await docRef.get();
      if (!doc.exists) return;

      final members = List<Map<String, dynamic>>.from(
        (doc.data()?['members'] as List? ?? const [])
            .map((entry) => Map<String, dynamic>.from(entry as Map)),
      );
      members.removeWhere((member) => member['uid'] == uid);

      if (members.isEmpty) {
        await docRef.delete();
        return;
      }

      await docRef.update({
        'members': members,
        'memberIds': FieldValue.arrayRemove([uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      TelemetryService.logError('SharedListRepository', 'Listeden ayrılınamadı', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteSharedList(String listId) async {
    try {
      await _listsCollection.doc(listId).delete();
      TelemetryService.logInfo('SharedListRepository', 'Ortak liste silindi: $listId');
    } catch (e) {
      TelemetryService.logWarning('SharedListRepository', 'Ortak liste silinemedi: $e');
    }
  }
}
