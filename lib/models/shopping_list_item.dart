import '../models/product.dart';
import '../services/database_service.dart';

class ShoppingListItem {
  final String id;
  final Product product;
  final int quantity;
  final bool isChecked;
  final DateTime addedAt;

  ShoppingListItem({
    required this.id,
    required this.product,
    this.quantity = 1,
    this.isChecked = false,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  ShoppingListItem copyWith({
    String? id,
    Product? product,
    int? quantity,
    bool? isChecked,
    DateTime? addedAt,
  }) {
    return ShoppingListItem(
      id: id ?? this.id,
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      isChecked: isChecked ?? this.isChecked,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'productBarcode': product.barcode,
    'quantity': quantity,
    'isChecked': isChecked,
    'addedAt': addedAt.toIso8601String(),
  };

  static ShoppingListItem? fromJson(Map<String, dynamic> json, {List<Product>? availableProducts}) {
    final barcode = json['productBarcode'] as String?;
    if (barcode == null) return null;
    final products = availableProducts ?? DatabaseService.products;
    final product = products.firstWhere(
      (p) => p.barcode == barcode,
      orElse: () => products.isNotEmpty ? products.first : Product(
        id: 'unknown',
        barcode: barcode,
        name: 'Ürün',
        turkishName: 'Ürün',
        description: '',
        turkishDescription: '',
        price: 0,
        costPrice: 0,
        imageUrl: '',
        category: 'Genel',
        turkishCategory: 'Genel',
      ),
    );

    return ShoppingListItem(
      id: json['id'] as String? ?? barcode,
      product: product,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      isChecked: json['isChecked'] as bool? ?? false,
      addedAt: json['addedAt'] != null ? DateTime.tryParse(json['addedAt']) ?? DateTime.now() : DateTime.now(),
    );
  }
}
