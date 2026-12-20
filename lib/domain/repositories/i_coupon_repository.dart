import '../../models/coupon.dart';

/// İndirim kuponları ve promosyon yönetimi için Domain katmanı soyut kontratı (Clean Architecture)
abstract class ICouponRepository {
  /// Sistemdeki geçerli tüm kuponları getirir (önce yerel önbellek, sonra sunucu).
  Future<List<Coupon>> getCoupons({bool forceRefresh = false});

  /// Kupon koduna göre tekil kupon arar.
  Future<Coupon?> getCouponByCode(String code);

  /// Yeni kupon ekler.
  Future<void> addCoupon(Coupon coupon);

  /// Kuponu koduna göre siler.
  Future<void> deleteCoupon(String code);
}
