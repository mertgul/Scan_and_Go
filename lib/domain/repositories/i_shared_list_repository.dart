import 'package:cloud_firestore/cloud_firestore.dart';

/// Çok kullanıcılı ortak alışveriş listesi (Shared List) için Domain katmanı
/// soyut kontratı. Mevcut `ISharedCartRepository` desenini izler.
abstract class ISharedListRepository {
  /// Belirli bir ortak listeyi gerçek zamanlı dinler.
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamSharedList(String listId);

  /// 6 haneli katılım koduna göre listeyi bulur.
  Future<DocumentSnapshot<Map<String, dynamic>>?> findListByCode(String code);

  /// Yeni bir ortak liste oluşturur.
  Future<void> createSharedList(String listId, Map<String, dynamic> listData);

  /// Listeye yeni üye ekler (members + memberIds birlikte).
  Future<void> addMember(String listId, Map<String, dynamic> memberData);

  /// Listedeki ürün kalemlerini günceller.
  Future<void> updateItems(String listId, List<Map<String, dynamic>> itemsJson);

  /// Liste durumunu günceller (active / completed).
  Future<void> updateStatus(String listId, String status);

  /// Üyeyi listeden çıkarır; son üye ayrıldığında listeyi siler.
  Future<void> leaveList(String listId, String uid);

  /// Listeyi kalıcı olarak siler.
  Future<void> deleteSharedList(String listId);
}
