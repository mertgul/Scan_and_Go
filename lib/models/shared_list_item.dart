import 'product.dart';
import '../services/database_service.dart';

/// Ortak alışveriş listesindeki tek bir ürün kalemi.
///
/// Firestore'da yalnızca barkod, adet ve işaretleme durumu saklanır; fiyat ve
/// ürün adı her istemcide güncel katalogdan çözülür.
class SharedListItem {
  final String barcode;
  final int quantity;
  final bool isChecked;
  final String? updatedByName;
  final DateTime? updatedAt;

  const SharedListItem({
    required this.barcode,
    this.quantity = 1,
    this.isChecked = false,
    this.updatedByName,
    this.updatedAt,
  });

  Product? get product => DatabaseService.getProductByBarcode(barcode);

  SharedListItem copyWith({
    String? barcode,
    int? quantity,
    bool? isChecked,
    String? updatedByName,
    DateTime? updatedAt,
  }) {
    return SharedListItem(
      barcode: barcode ?? this.barcode,
      quantity: quantity ?? this.quantity,
      isChecked: isChecked ?? this.isChecked,
      updatedByName: updatedByName ?? this.updatedByName,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'barcode': barcode,
        'quantity': quantity,
        'isChecked': isChecked,
        if (updatedByName != null) 'updatedByName': updatedByName,
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };

  factory SharedListItem.fromMap(Map<String, dynamic> map) {
    final updatedAtRaw = map['updatedAt'];
    return SharedListItem(
      barcode: (map['barcode'] ?? '').toString(),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      isChecked: map['isChecked'] == true,
      updatedByName: map['updatedByName']?.toString(),
      updatedAt: updatedAtRaw is String ? DateTime.tryParse(updatedAtRaw) : null,
    );
  }
}
