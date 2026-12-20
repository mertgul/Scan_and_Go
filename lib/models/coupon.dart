class Coupon {
  final String code;
  final double discountPercent;
  final bool isActive;

  Coupon({
    required this.code,
    required this.discountPercent,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'discountPercent': discountPercent,
      'isActive': isActive,
    };
  }

  factory Coupon.fromJson(Map<String, dynamic> json) {
    return Coupon(
      code: json['code'],
      discountPercent: (json['discountPercent'] as num).toDouble(),
      isActive: json['isActive'] ?? true,
    );
  }
}
