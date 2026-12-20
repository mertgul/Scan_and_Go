import '../../models/coupon.dart';
import '../repositories/i_coupon_repository.dart';

/// Kupon sorgulama ve doğrulama iş mantığını yöneten Clean Architecture Use Case.
class ApplyCouponUseCase {
  final ICouponRepository _repository;

  ApplyCouponUseCase(this._repository);

  Future<Coupon?> execute(String code) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) return null;

    final coupon = await _repository.getCouponByCode(cleanCode);
    if (coupon != null && coupon.isActive) {
      return coupon;
    }
    return null;
  }
}
