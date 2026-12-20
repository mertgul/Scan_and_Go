import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/product.dart';
import '../models/shared_list_item.dart';
import '../domain/repositories/i_shared_list_repository.dart';
import '../core/di/repository_locator.dart';

/// Ortak alışveriş listesi (Shared List) durum yönetimi.
///
/// Mevcut `SharedCartProvider` ile aynı gerçek zamanlı `onSnapshot` desenini
/// kullanır; ancak sepet/ödeme akışından tamamen ayrıdır. Böylece mevcut grup
/// sepeti davranışı değişmeden kalır.
class SharedListProvider with ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final ISharedListRepository? _repositoryOverride;

  FirebaseFirestore get _firestore => _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  ISharedListRepository get _repository =>
      _repositoryOverride ?? RepositoryLocator.sharedListRepository;

  SharedListProvider({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ISharedListRepository? repository,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        _repositoryOverride = repository;

  String? _listId;
  String? _code;
  bool _isSharedMode = false;
  String? _creatorId;
  String? _creatorName;
  List<Map<String, dynamic>> _members = [];
  List<SharedListItem> _items = [];
  String _status = 'none';
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;

  String? get listId => _listId;
  String? get code => _code;
  bool get isSharedMode => _isSharedMode;
  String? get creatorId => _creatorId;
  String? get creatorName => _creatorName;
  List<Map<String, dynamic>> get members => List.unmodifiable(_members);
  List<SharedListItem> get items => List.unmodifiable(_items);
  String get status => _status;
  bool get isCompleted => _status == 'completed';
  bool get isCreator => _creatorId != null && _creatorId == _auth.currentUser?.uid;

  int get totalItems => _items.length;
  int get checkedCount => _items.where((item) => item.isChecked).length;
  int get remainingCount => _items.where((item) => !item.isChecked).length;
  bool get isEmpty => _items.isEmpty;

  double get progress => _items.isEmpty ? 0.0 : checkedCount / totalItems;

  double get estimatedTotal => _items.fold(
        0.0,
        (total, item) => total + ((item.product?.effectivePrice ?? 0.0) * item.quantity),
      );

  /// Aynı barkod listede varsa mevcut kalemi döndürür.
  SharedListItem? findByBarcode(String barcode) {
    for (final item in _items) {
      if (item.barcode == barcode) return item;
    }
    return null;
  }

  /// Yeni bir ortak liste başlatır ve mevcut yerel listeyi başlangıç içeriği
  /// olarak kullanır. Yerel liste silinmez; kullanıcı ayrıldığında geri döner.
  Future<bool> startSharedList(
    String creatorName, {
    List<SharedListItem> initialItems = const [],
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final listId = 'sl_${DateTime.now().millisecondsSinceEpoch}';
    final listCode = _generateRandomCode();

    final listData = <String, dynamic>{
      'id': listId,
      'code': listCode,
      'creatorId': uid,
      'creatorName': creatorName,
      'status': 'active',
      'memberIds': [uid],
      'members': [
        {
          'uid': uid,
          'name': creatorName,
          'joinedAt': DateTime.now().toIso8601String(),
        }
      ],
      'items': initialItems
          .where((item) => item.barcode.isNotEmpty)
          .take(200)
          .map((item) => item.toMap())
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _repository.createSharedList(listId, listData);

    _listId = listId;
    _code = listCode;
    _isSharedMode = true;
    _creatorId = uid;
    _creatorName = creatorName;
    _members = List<Map<String, dynamic>>.from(listData['members'] as List);
    _items = initialItems.where((item) => item.barcode.isNotEmpty).toList();
    _status = 'active';

    _listenToList(listId);
    notifyListeners();
    return true;
  }

  /// 6 haneli kod ile aktif bir ortak listeye katılır.
  Future<bool> joinSharedList(String joinCode, String memberName) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final formattedCode = joinCode.trim().toUpperCase();
    if (formattedCode.isEmpty) return false;

    final doc = await _repository.findListByCode(formattedCode);
    if (doc == null) return false;

    final data = doc.data() ?? {};
    final membersList = List<Map<String, dynamic>>.from(
      (data['members'] as List? ?? const [])
          .map((entry) => Map<String, dynamic>.from(entry as Map)),
    );

    final alreadyMember = membersList.any((member) => member['uid'] == uid);
    if (!alreadyMember) {
      final memberMap = <String, dynamic>{
        'uid': uid,
        'name': memberName,
        'joinedAt': DateTime.now().toIso8601String(),
      };
      await _repository.addMember(doc.id, memberMap);
      membersList.add(memberMap);
    }

    _listId = doc.id;
    _code = formattedCode;
    _isSharedMode = true;
    _creatorId = data['creatorId'];
    _creatorName = data['creatorName'];
    _members = membersList;
    _status = data['status'] ?? 'active';
    _items = _parseItems(data['items']);

    _listenToList(doc.id);
    notifyListeners();
    return true;
  }

  Future<void> leaveSharedList() async {
    final uid = _auth.currentUser?.uid;
    if (_listId != null && uid != null) {
      try {
        await _repository.leaveList(_listId!, uid);
      } catch (e) {
        debugPrint('[SharedListProvider] Listeden ayrılma hatası: $e');
      }
    }
    _resetState();
  }

  /// Listeye ürün ekler; aynı ürün varsa adedini artırır.
  Future<void> addProduct(
    Product product, {
    required String userName,
    int quantity = 1,
  }) async {
    if (!_isSharedMode || _listId == null || isCompleted) return;

    await _mutateItems((items) {
      final index = items.indexWhere((item) => item['barcode'] == product.barcode);
      if (index >= 0) {
        final current = (items[index]['quantity'] as num?)?.toInt() ?? 1;
        items[index]['quantity'] = current + quantity;
        items[index]['updatedByName'] = userName;
        items[index]['updatedAt'] = DateTime.now().toIso8601String();
      } else {
        items.add(SharedListItem(
          barcode: product.barcode,
          quantity: quantity,
          updatedByName: userName,
          updatedAt: DateTime.now(),
        ).toMap());
      }
    });
  }

  Future<void> setQuantity(
    String barcode,
    int quantity, {
    required String userName,
  }) async {
    if (!_isSharedMode || _listId == null || isCompleted) return;

    await _mutateItems((items) {
      final index = items.indexWhere((item) => item['barcode'] == barcode);
      if (index < 0) return;
      if (quantity <= 0) {
        items.removeAt(index);
      } else {
        items[index]['quantity'] = quantity;
        items[index]['updatedByName'] = userName;
        items[index]['updatedAt'] = DateTime.now().toIso8601String();
      }
    });
  }

  Future<void> toggleChecked(String barcode, {required String userName}) async {
    if (!_isSharedMode || _listId == null || isCompleted) return;

    await _mutateItems((items) {
      final index = items.indexWhere((item) => item['barcode'] == barcode);
      if (index < 0) return;
      items[index]['isChecked'] = items[index]['isChecked'] != true;
      items[index]['updatedByName'] = userName;
      items[index]['updatedAt'] = DateTime.now().toIso8601String();
    });
  }

  Future<void> removeItem(String barcode) async {
    if (!_isSharedMode || _listId == null || isCompleted) return;
    await _mutateItems((items) {
      items.removeWhere((item) => item['barcode'] == barcode);
    });
  }

  Future<void> clearItems() async {
    if (!_isSharedMode || _listId == null || isCompleted) return;
    await _mutateItems((items) => items.clear());
  }

  /// Listeyi salt okunur "tamamlandı" durumuna alır.
  Future<void> markCompleted() async {
    if (_listId == null || !_isSharedMode) return;
    await _repository.updateStatus(_listId!, 'completed');
    _status = 'completed';
    notifyListeners();
  }

  Future<void> _mutateItems(void Function(List<Map<String, dynamic>> items) mutation) async {
    final listId = _listId;
    if (listId == null) return;

    final docRef = _firestore.collection('shared_lists').doc(listId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final items = List<Map<String, dynamic>>.from(
        (data['items'] as List? ?? const [])
            .map((entry) => Map<String, dynamic>.from(entry as Map)),
      );

      mutation(items);

      transaction.update(docRef, {
        'items': items,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  void _listenToList(String listId) {
    _subscription?.cancel();
    _subscription = _repository.streamSharedList(listId).listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        applyRemoteData(snapshot.data()!);
      }
    });
  }

  /// Firestore anlık görüntüsünü yerel duruma uygular.
  ///
  /// Gerçek zamanlı dinleyici tarafından çağrılır; birim testlerinde doğrudan
  /// beslenebilmesi için görünür bırakılmıştır.
  @visibleForTesting
  void applyRemoteData(Map<String, dynamic> data) {
    _isSharedMode = true;
    _status = data['status'] ?? 'active';
    _members = List<Map<String, dynamic>>.from(
      (data['members'] as List? ?? const [])
          .map((entry) => Map<String, dynamic>.from(entry as Map)),
    );
    _items = _parseItems(data['items']);
    notifyListeners();
  }

  List<SharedListItem> _parseItems(dynamic rawItems) {
    if (rawItems is! List) return const [];
    return rawItems
        .whereType<Map>()
        .map((entry) => SharedListItem.fromMap(Map<String, dynamic>.from(entry)))
        .where((item) => item.barcode.isNotEmpty)
        .toList();
  }

  void _resetState() {
    _subscription?.cancel();
    _subscription = null;
    _listId = null;
    _code = null;
    _isSharedMode = false;
    _creatorId = null;
    _creatorName = null;
    _members = [];
    _items = [];
    _status = 'none';
    notifyListeners();
  }

  String _generateRandomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random();
    return List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
