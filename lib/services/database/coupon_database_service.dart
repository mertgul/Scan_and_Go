import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../models/coupon.dart';

class CouponDatabaseService {
  static final _couponsCollection = FirebaseFirestore.instance.collection('coupons');

  static Future<void> addCoupon(Coupon coupon, List<Coupon> localCouponsList) async {
    try {
      await _couponsCollection.doc(coupon.code).set(coupon.toJson());
    } catch (e) {
      debugPrint('Firestore addCoupon error: $e');
    }
    localCouponsList.removeWhere((c) => c.code == coupon.code);
    localCouponsList.add(coupon);
  }

  static Future<void> deleteCoupon(String code, List<Coupon> localCouponsList) async {
    try {
      await _couponsCollection.doc(code).delete();
    } catch (e) {
      debugPrint('Firestore deleteCoupon error: $e');
    }
    localCouponsList.removeWhere((c) => c.code == code);
  }
}
