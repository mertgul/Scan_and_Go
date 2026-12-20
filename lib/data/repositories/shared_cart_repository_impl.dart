import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_shared_cart_repository.dart';

/// Clean Architecture uyumlu SharedCartRepository implementasyonu.
/// Çok kullanıcılı sepet oturumlarını ve eşzamanlı kilit mekanizmasını Firestore üzerinden yönetir.
class SharedCartRepositoryImpl implements ISharedCartRepository {
  final FirebaseFirestore? _firestoreInstance;

  SharedCartRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _cartsCollection => _firestore.collection('shared_carts');

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamSharedCart(String cartId) {
    return _cartsCollection.doc(cartId).snapshots();
  }

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>?> findCartByCode(String code) async {
    try {
      final query = await _cartsCollection
          .where('code', isEqualTo: code.trim().toUpperCase())
          .where('status', isEqualTo: 'active')
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return query.docs.first;
      }
    } catch (e) {
      TelemetryService.logWarning('SharedCartRepository', 'Ortak sepet kodla aranamadı ($code): $e');
    }
    return null;
  }

  @override
  Future<void> createSharedCart(String cartId, Map<String, dynamic> cartData) async {
    try {
      await _cartsCollection.doc(cartId).set(cartData);
      TelemetryService.logInfo('SharedCartRepository', 'Yeni ortak sepet oluşturuldu: $cartId');
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Ortak sepet oluşturulamadı', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateSharedCart(String cartId, Map<String, dynamic> data) async {
    try {
      await _cartsCollection.doc(cartId).update(data);
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Ortak sepet güncellenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> addMember(String cartId, Map<String, dynamic> memberData) async {
    try {
      await _cartsCollection.doc(cartId).update({
        'members': FieldValue.arrayUnion([memberData]),
        'memberIds': FieldValue.arrayUnion([memberData['uid']]),
      });
      TelemetryService.logInfo('SharedCartRepository', 'Sepete üye eklendi ($cartId): ${memberData['name']}');
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Üye eklenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateCartItems(String cartId, List<Map<String, dynamic>> itemsJson) async {
    try {
      await _cartsCollection.doc(cartId).update({
        'items': itemsJson,
      });
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Sepet ürünleri güncellenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> setLockStatus(String cartId, bool isLocked) async {
    try {
      await _cartsCollection.doc(cartId).update({
        'isLocked': isLocked,
      });
      TelemetryService.logInfo('SharedCartRepository', 'Sepet ($cartId) kilit durumu: $isLocked');
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Kilit durumu değiştirilemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateMemberPayment(String cartId, String uid, Map<String, dynamic> paymentInfo) async {
    try {
      await _cartsCollection.doc(cartId).update({
        'payments.$uid': paymentInfo,
      });
      TelemetryService.logInfo('SharedCartRepository', 'Üye ($uid) ödeme kaydı güncellendi.');
    } catch (e) {
      TelemetryService.logError('SharedCartRepository', 'Ödeme kaydı güncellenemedi', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteSharedCart(String cartId) async {
    try {
      await _cartsCollection.doc(cartId).delete();
      TelemetryService.logInfo('SharedCartRepository', 'Ortak sepet silindi: $cartId');
    } catch (e) {
      TelemetryService.logWarning('SharedCartRepository', 'Ortak sepet silinemedi: $e');
    }
  }
}
