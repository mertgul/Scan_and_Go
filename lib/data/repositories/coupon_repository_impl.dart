import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/logging/telemetry_service.dart';
import '../../domain/repositories/i_coupon_repository.dart';
import '../../models/coupon.dart';
import '../datasources/local/local_storage_engine.dart';

/// Clean Architecture uyumlu CouponRepository implementasyonu.
/// Çevrimdışı öncelikli (Offline-First) ve RAM indeksli çalışır.
class CouponRepositoryImpl implements ICouponRepository {
  final FirebaseFirestore? _firestoreInstance;

  CouponRepositoryImpl({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _firestore => _firestoreInstance ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _couponsCollection => _firestore.collection('coupons');

  static final List<Coupon> _defaultInitialCoupons = [
    Coupon(code: 'SAVE10', discountPercent: 0.10),
    Coupon(code: 'SAVE20', discountPercent: 0.20),
  ];

  @override
  Future<List<Coupon>> getCoupons({bool forceRefresh = false}) async {
    final cached = LocalStorageEngine.getAllCoupons();
    if (cached.isNotEmpty && !forceRefresh) {
      _syncCouponsWithServer();
      return cached;
    }

    try {
      final snapshot = await _couponsCollection
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      if (snapshot.docs.isNotEmpty) {
        final coupons = snapshot.docs.map((doc) => Coupon.fromJson(doc.data())).toList();
        await LocalStorageEngine.saveCoupons(coupons);
        return coupons;
      }
    } catch (e) {
      TelemetryService.logWarning('CouponRepository', 'Sunucudan kuponlar çekilemedi: $e');
    }

    if (cached.isNotEmpty) return cached;

    // Hiç kupon yoksa varsayılan kuponları kaydet ve dön
    await LocalStorageEngine.saveCoupons(_defaultInitialCoupons);
    return _defaultInitialCoupons;
  }

  Future<void> _syncCouponsWithServer() async {
    try {
      final snapshot = await _couponsCollection
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
      if (snapshot.docs.isNotEmpty) {
        final serverCoupons = snapshot.docs.map((doc) => Coupon.fromJson(doc.data())).toList();
        await LocalStorageEngine.saveCoupons(serverCoupons);
        TelemetryService.logDebug('CouponRepository', 'Kuponlar sunucuyla senkronize edildi.');
      }
    } catch (_) {}
  }

  @override
  Future<Coupon?> getCouponByCode(String code) async {
    final cleanCode = code.toUpperCase().trim();
    final cached = LocalStorageEngine.getCouponByCode(cleanCode);
    if (cached != null) return cached;

    try {
      final doc = await _couponsCollection.doc(cleanCode).get();
      if (doc.exists && doc.data() != null) {
        final coupon = Coupon.fromJson(doc.data()!);
        await LocalStorageEngine.putCoupon(coupon);
        return coupon;
      }
    } catch (e) {
      TelemetryService.logWarning('CouponRepository', 'Kupon Firestore\'dan sorgulanamadı: $e');
    }

    return null;
  }

  @override
  Future<void> addCoupon(Coupon coupon) async {
    await LocalStorageEngine.putCoupon(coupon);
    try {
      await _couponsCollection.doc(coupon.code.toUpperCase()).set(coupon.toJson());
      TelemetryService.logInfo('CouponRepository', 'Kupon eklendi: ${coupon.code}');
    } catch (e) {
      TelemetryService.logError('CouponRepository', 'Kupon Firestore\'a eklenemedi', error: e);
    }
  }

  @override
  Future<void> deleteCoupon(String code) async {
    final cleanCode = code.toUpperCase().trim();
    await LocalStorageEngine.removeCoupon(cleanCode);
    try {
      await _couponsCollection.doc(cleanCode).delete();
      TelemetryService.logInfo('CouponRepository', 'Kupon silindi: $cleanCode');
    } catch (e) {
      TelemetryService.logError('CouponRepository', 'Kupon Firestore\'dan silinemedi', error: e);
    }
  }
}
