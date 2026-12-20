import 'package:cloud_firestore/cloud_firestore.dart';
import 'cart_item.dart';

class Receipt {
  final String id;
  final DateTime date;
  final List<CartItem> items;
  final double subtotal;
  final double savings;
  final double tax;
  final double totalAmount;
  final String paymentMethod;
  final String qrData;
  final String? userId;
  final String? storeId;
  final String auditStatus; // 'none', 'pending', 'approved', 'rejected'
  final double loyaltyDiscount;
  final int loyaltyPointsUsed;
  final bool isServerVerified;

  Receipt({
    required this.id,
    required this.date,
    required this.items,
    required this.subtotal,
    required this.savings,
    required this.tax,
    required this.totalAmount,
    required this.paymentMethod,
    required this.qrData,
    this.userId,
    this.storeId,
    this.auditStatus = 'none',
    this.loyaltyDiscount = 0.0,
    this.loyaltyPointsUsed = 0,
    this.isServerVerified = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'items': items.map((item) => item.toJson()).toList(),
      'subtotal': subtotal,
      'savings': savings,
      'tax': tax,
      'totalAmount': totalAmount,
      'paymentMethod': paymentMethod,
      'qrData': qrData,
      'userId': userId,
      'storeId': storeId,
      'auditStatus': auditStatus,
      'loyaltyDiscount': loyaltyDiscount,
      'loyaltyPointsUsed': loyaltyPointsUsed,
      'isServerVerified': isServerVerified,
    };
  }

  factory Receipt.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    if (json['date'] is Timestamp) {
      parsedDate = (json['date'] as Timestamp).toDate();
    } else if (json['date'] is String) {
      parsedDate = DateTime.parse(json['date']);
    } else {
      parsedDate = DateTime.now();
    }

    return Receipt(
      id: json['id'],
      date: parsedDate,
      items: (json['items'] as List)
          .map((item) => CartItem.fromJson(item))
          .toList(),
      subtotal: (json['subtotal'] as num).toDouble(),
      savings: (json['savings'] as num).toDouble(),
      tax: (json['tax'] as num).toDouble(),
      totalAmount: (json['totalAmount'] as num).toDouble(),
      paymentMethod: json['paymentMethod'],
      qrData: json['qrData'],
      userId: json['userId'],
      storeId: json['storeId'],
      auditStatus: json['auditStatus'] ?? 'none',
      loyaltyDiscount: (json['loyaltyDiscount'] as num?)?.toDouble() ?? 0.0,
      loyaltyPointsUsed: (json['loyaltyPointsUsed'] as num?)?.toInt() ?? 0,
      isServerVerified: json['isServerVerified'] == true,
    );
  }
}
