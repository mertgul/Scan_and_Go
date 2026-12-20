import 'package:cloud_firestore/cloud_firestore.dart';

/// Çok kullanıcılı ortak sepet (Shared Cart) yönetimi için Domain katmanı soyut kontratı (Clean Architecture)
abstract class ISharedCartRepository {
  /// Belirli bir ortak sepeti gerçek zamanlı dinler (Stream).
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamSharedCart(String cartId);

  /// 6 haneli katılım koduna göre sepet dokümanını bulur.
  Future<DocumentSnapshot<Map<String, dynamic>>?> findCartByCode(String code);

  /// Yeni bir ortak sepet oturumu başlatır.
  Future<void> createSharedCart(String cartId, Map<String, dynamic> cartData);

  /// Sepet genel verilerini veya durumunu günceller.
  Future<void> updateSharedCart(String cartId, Map<String, dynamic> data);

  /// Sepete yeni üye ekler.
  Future<void> addMember(String cartId, Map<String, dynamic> memberData);

  /// Sepetteki ürün listesini günceller.
  Future<void> updateCartItems(String cartId, List<Map<String, dynamic>> itemsJson);

  /// Sepet kilitleme/açma durumunu günceller.
  Future<void> setLockStatus(String cartId, bool isLocked);

  /// Üyenin ödeme durumunu günceller.
  Future<void> updateMemberPayment(String cartId, String uid, Map<String, dynamic> paymentInfo);

  /// Sepeti kalıcı olarak siler veya kapatır.
  Future<void> deleteSharedCart(String cartId);
}
