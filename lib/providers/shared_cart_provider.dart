import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/product.dart';
import '../models/cart_item.dart';
import '../models/store.dart';
import '../models/receipt.dart';
import '../services/storage_service.dart';
import '../services/server_checkout_service.dart';
import '../services/gate_security_token_service.dart';
import '../core/config/app_environment.dart';
import '../core/errors/app_exception.dart';
import '../domain/repositories/i_shared_cart_repository.dart';
import '../core/di/repository_locator.dart';

class SharedCartProvider with ChangeNotifier {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final ISharedCartRepository? _repositoryOverride;

  FirebaseFirestore get _firestore {
    if (_firestoreOverride != null) return _firestoreOverride;
    return FirebaseFirestore.instance;
  }

  FirebaseAuth get _auth {
    if (_authOverride != null) return _authOverride;
    return FirebaseAuth.instance;
  }

  ISharedCartRepository get _repository {
    if (_repositoryOverride != null) return _repositoryOverride;
    return RepositoryLocator.sharedCartRepository;
  }

  SharedCartProvider({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ISharedCartRepository? repository,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        _repositoryOverride = repository;

  String? _sharedCartId;
  String? _code;
  bool _isSharedMode = false;
  String? _creatorId;
  String? _creatorName;
  String? _storeId;
  List<Map<String, dynamic>> _members = [];
  List<CartItem> _items = [];
  final Map<String, String> _itemAddedBy = {};
  String _status = 'none'; // 'none', 'active', 'checking_out', 'completed'
  String _splitType = 'equal'; // 'single', 'equal', 'itemized'
  Map<String, dynamic> _payments = {};
  bool _isLocked = false;
  
  StreamSubscription<DocumentSnapshot>? _cartSubscription;

  String? get sharedCartId => _sharedCartId;
  String? get code => _code;
  bool get isSharedMode => _isSharedMode;
  String? get creatorId => _creatorId;
  String? get creatorName => _creatorName;
  String? get storeId => _storeId;
  List<Map<String, dynamic>> get members => _members;
  List<CartItem> get items => _items;
  String get status => _status;
  String get splitType => _splitType;
  Map<String, dynamic> get payments => _payments;
  bool get isLocked => _isLocked || _status == 'checking_out' || _status == 'completed';

  bool get isCreator => _creatorId == _auth.currentUser?.uid;

  /// Belirli bir ürünü sepete ekleyen üyenin adı (varsa).
  String? addedByNameFor(String productId) => _itemAddedBy[productId];

  int get totalItems => _items.fold(0, (acc, item) => acc + item.quantity);
  double get subtotal => _items.fold(0.0, (acc, item) => acc + item.totalOriginalPrice);
  double get totalSavings => _items.fold(0.0, (acc, item) => acc + item.totalSavings);
  double get tax => max(0.0, (subtotal - totalSavings) * 0.10);
  double get total => max(0.0, (subtotal - totalSavings) + tax);

  // Split calculations
  double getPersonalShare(String uid) {
    if (_status != 'checking_out') return 0.0;
    final paymentInfo = _payments[uid];
    if (paymentInfo == null) return 0.0;
    return (paymentInfo['amount'] as num).toDouble();
  }

  String getPersonalPaymentStatus(String uid) {
    if (_status != 'checking_out') return 'pending';
    final paymentInfo = _payments[uid];
    if (paymentInfo == null) return 'pending';
    return paymentInfo['status'] ?? 'pending';
  }

  Future<void> startSharedCart(Store store, String creatorName) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final randomCode = _generateRandomCode();
    final cartId = 'sc_${DateTime.now().millisecondsSinceEpoch}';

    final cartData = {
      'id': cartId,
      'code': randomCode,
      'storeId': store.id,
      'creatorId': uid,
      'creatorName': creatorName,
      'status': 'active',
      'isLocked': false,
      'memberIds': [uid],
      'members': [
        {'uid': uid, 'name': creatorName}
      ],
      'items': [],
      'splitType': 'equal',
      'payments': {},
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _repository.createSharedCart(cartId, cartData);
    _sharedCartId = cartId;
    _code = randomCode;
    _isSharedMode = true;
    _creatorId = uid;
    _creatorName = creatorName;
    _storeId = store.id;
    _status = 'active';
    _isLocked = false;

    _listenToCart(cartId);
    notifyListeners();
  }

  Future<void> toggleLock(bool lock) async {
    _isLocked = lock;
    notifyListeners();
    if (_sharedCartId != null) {
      try {
        await _repository.setLockStatus(_sharedCartId!, lock);
      } catch (e) {
        debugPrint('Error updating lock status in repository: $e');
      }
    }
  }

  Future<bool> joinSharedCart(String joinCode, String memberName) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final formattedCode = joinCode.trim().toUpperCase();
    final doc = await _repository.findCartByCode(formattedCode);
    if (doc == null) return false;

    final data = doc.data() ?? {};

    // Add member to the array
    final List membersList = data['members'] ?? [];
    
    // Check if already in group
    bool exists = membersList.any((m) => m['uid'] == uid);
    if (!exists) {
      final memberMap = {'uid': uid, 'name': memberName};
      membersList.add(memberMap);
      await _repository.addMember(doc.id, memberMap);
    }

    _sharedCartId = doc.id;
    _code = formattedCode;
    _isSharedMode = true;
    _creatorId = data['creatorId'];
    _creatorName = data['creatorName'];
    _storeId = data['storeId'];
    _status = data['status'] ?? 'active';
    _isLocked = data['isLocked'] == true;

    _listenToCart(doc.id);
    notifyListeners();
    return true;
  }

  void _listenToCart(String cartId) {
    _cartSubscription?.cancel();
    _cartSubscription = _repository.streamSharedCart(cartId).listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        final data = snapshot.data()!;
        _status = data['status'] ?? 'none';
        _splitType = data['splitType'] ?? 'equal';
        _payments = data['payments'] ?? {};
        _isLocked = data['isLocked'] == true;
        
        final List membersRaw = data['members'] ?? [];
        _members = membersRaw.map((m) => Map<String, dynamic>.from(m)).toList();

        final List itemsRaw = data['items'] ?? [];
        _itemAddedBy.clear();
        _items = itemsRaw.map((itemMap) {
          final prod = Product.fromJson(itemMap['product']);
          final qty = itemMap['quantity'] ?? 1;
          final addedByName = itemMap['addedByName']?.toString();
          if (addedByName != null && addedByName.isNotEmpty) {
            _itemAddedBy[prod.id] = addedByName;
          }
          return CartItem(product: prod, quantity: qty);
        }).toList();

        notifyListeners();
      }
    });
  }

  Future<void> addItem(Product product, String userName) async {
    if (isLocked) {
      throw CartLockedException('Ortak sepet kilitlidir veya ödeme aşamasındadır. Yeni ürün eklenemez.');
    }
    if (_sharedCartId == null) return;

    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(cartDocRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final List itemsList = data['items'] ?? [];

      int index = -1;
      for (int i = 0; i < itemsList.length; i++) {
        if (itemsList[i]['product']['id'] == product.id) {
          index = i;
          break;
        }
      }

      if (index >= 0) {
        itemsList[index]['quantity'] = (itemsList[index]['quantity'] ?? 0) + 1;
      } else {
        itemsList.add({
          'product': product.toJson(),
          'quantity': 1,
          'addedBy': uid,
          'addedByName': userName,
        });
      }

      transaction.update(cartDocRef, {'items': itemsList});
    });
  }

  Future<void> decrementItem(Product product) async {
    if (isLocked) {
      throw CartLockedException('Ortak sepet kilitlidir veya ödeme aşamasındadır. Ürün adeti azaltılamaz.');
    }
    if (_sharedCartId == null) return;

    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(cartDocRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final List itemsList = data['items'] ?? [];

      int index = -1;
      for (int i = 0; i < itemsList.length; i++) {
        if (itemsList[i]['product']['id'] == product.id) {
          index = i;
          break;
        }
      }

      if (index >= 0) {
        final currentQty = itemsList[index]['quantity'] ?? 1;
        if (currentQty > 1) {
          itemsList[index]['quantity'] = currentQty - 1;
        } else {
          itemsList.removeAt(index);
        }
        transaction.update(cartDocRef, {'items': itemsList});
      }
    });
  }

  Future<void> removeItem(Product product) async {
    if (isLocked) {
      throw CartLockedException('Ortak sepet kilitlidir veya ödeme aşamasındadır. Ürün silinemez.');
    }
    if (_sharedCartId == null) return;

    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(cartDocRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final List itemsList = data['items'] ?? [];

      itemsList.removeWhere((item) => item['product']['id'] == product.id);
      transaction.update(cartDocRef, {'items': itemsList});
    });
  }

  Future<void> updateQuantity(Product product, int quantity) async {
    if (isLocked) {
      throw CartLockedException('Ortak sepet kilitlidir veya ödeme aşamasındadır. Ürün adeti güncellenemez.');
    }
    if (_sharedCartId == null) return;

    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(cartDocRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final List itemsList = data['items'] ?? [];

      int index = -1;
      for (int i = 0; i < itemsList.length; i++) {
        if (itemsList[i]['product']['id'] == product.id) {
          index = i;
          break;
        }
      }

      if (index >= 0) {
        if (quantity <= 0) {
          itemsList.removeAt(index);
        } else {
          itemsList[index]['quantity'] = quantity;
        }
        transaction.update(cartDocRef, {'items': itemsList});
      }
    });
  }

  Future<void> leaveSharedCart() async {
    final uid = _auth.currentUser?.uid;
    if (_sharedCartId != null && uid != null) {
      final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);
      final doc = await cartDocRef.get();
      if (doc.exists) {
        final List membersList = doc.data()?['members'] ?? [];
        membersList.removeWhere((m) => m['uid'] == uid);
        if (membersList.isEmpty) {
          await cartDocRef.delete();
        } else {
          await cartDocRef.update({
            'members': membersList,
            'memberIds': FieldValue.arrayRemove([uid]),
          });
        }
      }
    }

    _cartSubscription?.cancel();
    _cartSubscription = null;
    _sharedCartId = null;
    _code = null;
    _isSharedMode = false;
    _creatorId = null;
    _creatorName = null;
    _storeId = null;
    _members = [];
    _items = [];
    _itemAddedBy.clear();
    _status = 'none';
    _splitType = 'equal';
    _payments = {};
    _isLocked = false;
    notifyListeners();
  }

  Future<void> setSplitTypeAndCheckOut(String splitTypeVal) async {
    if (_sharedCartId == null) return;

    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);
    final cartTotal = total;

    final Map<String, dynamic> calculatedPayments = {};

    if (splitTypeVal == 'single') {
      for (var member in _members) {
        final memberUid = member['uid'];
        calculatedPayments[memberUid] = {
          'amount': memberUid == _creatorId ? cartTotal : 0.0,
          'status': memberUid == _creatorId ? 'pending' : 'paid',
        };
      }
    } else if (splitTypeVal == 'equal') {
      final share = double.parse((cartTotal / _members.length).toStringAsFixed(2));
      for (var member in _members) {
        calculatedPayments[member['uid']] = {
          'amount': share,
          'status': 'pending',
        };
      }
    } else {
      final doc = await cartDocRef.get();
      final List itemsRaw = doc.data()?['items'] ?? [];
      
      final Map<String, double> personalSubtotals = {};
      for (var member in _members) {
        personalSubtotals[member['uid']] = 0.0;
      }

      for (var itemMap in itemsRaw) {
        final addedBy = itemMap['addedBy'] ?? _creatorId;
        final productPrice = (itemMap['product']['discountPrice'] ?? itemMap['product']['price'] ?? 0.0) as num;
        final qty = (itemMap['quantity'] ?? 1) as num;
        final itemTotal = (productPrice * qty).toDouble();
        personalSubtotals[addedBy] = (personalSubtotals[addedBy] ?? 0.0) + itemTotal;
      }

      final double totalPersonalSubtotal = personalSubtotals.values.fold(0.0, (acc, val) => acc + val);
      
      for (var member in _members) {
        final memberUid = member['uid'];
        final sub = personalSubtotals[memberUid] ?? 0.0;
        final ratio = totalPersonalSubtotal > 0 ? (sub / totalPersonalSubtotal) : (1.0 / _members.length);
        final calculatedShare = double.parse((cartTotal * ratio).toStringAsFixed(2));

        calculatedPayments[memberUid] = {
          'amount': calculatedShare,
          'status': calculatedShare > 0 ? 'pending' : 'paid',
        };
      }
    }

    await cartDocRef.update({
      'splitType': splitTypeVal,
      'payments': calculatedPayments,
      'status': 'checking_out',
      'isLocked': true,
    });
    _isLocked = true;
    _status = 'checking_out';
    notifyListeners();
  }

  Future<Receipt?> payPersonalShare(
    double amount,
    String paymentMethod, {
    String? paymentSessionId,
  }) async {
    if (_sharedCartId == null) return null;

    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;

    // 1. Öncelikli: Sunucu tarafında atomik doğrulama, bakiye düşümü ve imzalı SG_GATE_v2 fiş üretimi
    try {
      final serverReceipt = await ServerCheckoutService.paySharedCartShare(
        sharedCartId: _sharedCartId!,
        paymentMethod: paymentMethod,
        paymentSessionId: paymentSessionId,
        explicitUserId: uid,
      );
      await StorageService.saveReceipt(serverReceipt);
      return serverReceipt;
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('yetersiz') ||
          errStr.contains('failed-precondition') ||
          errStr.contains('permission-denied') ||
          errStr.contains('invalid-argument') ||
          errStr.contains('unauthenticated')) {
        rethrow;
      }
      if (AppEnvironment.isProduction) {
        throw SecurityValidationException(
          'Production ortamında grup ödemesi için sunucu doğrulaması zorunludur.',
          code: 'SERVER_CHECKOUT_REQUIRED',
        );
      }
      debugPrint('[SharedCartProvider] Dev/Staging grup ödeme yerel fallback: $e');
    }

    // 2. Yalnızca Dev/Staging çevrimdışı fallback
    final cartDocRef = _firestore.collection('shared_carts').doc(_sharedCartId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(cartDocRef);
      if (!snapshot.exists) return;

      final data = snapshot.data() ?? {};
      final Map<String, dynamic> paymentsMap = Map<String, dynamic>.from(data['payments'] ?? {});

      if (paymentsMap.containsKey(uid)) {
        paymentsMap[uid]['status'] = 'paid';
      }

      bool allPaid = true;
      paymentsMap.forEach((key, val) {
        if (val['status'] != 'paid') {
          allPaid = false;
        }
      });

      if (allPaid) {
        transaction.update(cartDocRef, {
          'payments': paymentsMap,
          'status': 'completed'
        });
      } else {
        transaction.update(cartDocRef, {
          'payments': paymentsMap
        });
      }
    });

    final random = Random();
    final receiptId = 'SG-${DateTime.now().millisecondsSinceEpoch}-${random.nextInt(900) + 100}';
    final qrData = GateSecurityTokenService.generateGateToken(
      statusPrefix: 'AUDIT_REQUIRED',
      receiptId: receiptId,
      validDuration: const Duration(minutes: 2),
    );

    final finalReceipt = Receipt(
      id: receiptId,
      date: DateTime.now(),
      items: _items,
      subtotal: subtotal,
      savings: totalSavings,
      tax: tax,
      totalAmount: amount,
      paymentMethod: '$paymentMethod (Grup Ödemesi)',
      qrData: qrData,
      userId: uid,
      storeId: _storeId,
      auditStatus: 'pending',
    );

    await StorageService.saveReceipt(finalReceipt);

    return finalReceipt;
  }

  String _generateRandomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random();
    return List.generate(6, (index) => chars[rand.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    _cartSubscription?.cancel();
    super.dispose();
  }
}
