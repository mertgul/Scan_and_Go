class Product {
  final String id;
  final String barcode;
  final String name;
  final String turkishName;
  final String description;
  final String turkishDescription;
  final double price;
  final double costPrice;
  final String imageUrl;
  final String category;
  final String turkishCategory;
  final double? discountPrice;
  final int stockQuantity;
  final int? aisleX;
  final int? aisleY;
  final bool requiresAgeCheck;
  final bool hasSecurityTag;
  final bool isWeighted;
  final String unit; // 'adet', 'kg', 'g', 'lt'
  final int? weightGrams;
  final String? itemPluCode;

  Product({
    required this.id,
    required this.barcode,
    required this.name,
    required this.turkishName,
    required this.description,
    required this.turkishDescription,
    required this.price,
    required this.costPrice,
    required this.imageUrl,
    required this.category,
    required this.turkishCategory,
    this.discountPrice,
    this.stockQuantity = 10,
    this.aisleX,
    this.aisleY,
    this.requiresAgeCheck = false,
    this.hasSecurityTag = false,
    this.isWeighted = false,
    this.unit = 'adet',
    this.weightGrams,
    this.itemPluCode,
  });

  double get effectivePrice => discountPrice ?? price;
  bool get hasDiscount => discountPrice != null;
  double get savings => hasDiscount ? (price - discountPrice!) : 0.0;

  Product copyWith({
    String? id,
    String? barcode,
    String? name,
    String? turkishName,
    String? description,
    String? turkishDescription,
    double? price,
    double? costPrice,
    String? imageUrl,
    String? category,
    String? turkishCategory,
    double? discountPrice,
    int? stockQuantity,
    int? aisleX,
    int? aisleY,
    bool? requiresAgeCheck,
    bool? hasSecurityTag,
    bool? isWeighted,
    String? unit,
    int? weightGrams,
    String? itemPluCode,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      turkishName: turkishName ?? this.turkishName,
      description: description ?? this.description,
      turkishDescription: turkishDescription ?? this.turkishDescription,
      price: price ?? this.price,
      costPrice: costPrice ?? this.costPrice,
      imageUrl: imageUrl ?? this.imageUrl,
      category: category ?? this.category,
      turkishCategory: turkishCategory ?? this.turkishCategory,
      discountPrice: discountPrice ?? this.discountPrice,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      aisleX: aisleX ?? this.aisleX,
      aisleY: aisleY ?? this.aisleY,
      requiresAgeCheck: requiresAgeCheck ?? this.requiresAgeCheck,
      hasSecurityTag: hasSecurityTag ?? this.hasSecurityTag,
      isWeighted: isWeighted ?? this.isWeighted,
      unit: unit ?? this.unit,
      weightGrams: weightGrams ?? this.weightGrams,
      itemPluCode: itemPluCode ?? this.itemPluCode,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'barcode': barcode,
      'name': name,
      'turkishName': turkishName,
      'description': description,
      'turkishDescription': turkishDescription,
      'price': price,
      'costPrice': costPrice,
      'imageUrl': imageUrl,
      'category': category,
      'turkishCategory': turkishCategory,
      'discountPrice': discountPrice,
      'stockQuantity': stockQuantity,
      'aisleX': aisleX,
      'aisleY': aisleY,
      'requiresAgeCheck': requiresAgeCheck,
      'hasSecurityTag': hasSecurityTag,
      'isWeighted': isWeighted,
      'unit': unit,
      'weightGrams': weightGrams,
      'itemPluCode': itemPluCode,
    };
  }

  /// Firestore veya yerel önbellekten gelen ürün verisini güvenli şekilde dönüştürür.
  ///
  /// Eski kayıtlarda eksik/`null` alan bulunabildiği için tüm alanlar
  /// varsayılan değerlerle tolere edilir. Tek bir bozuk dokümanın tüm
  /// kataloğun yüklenmesini engellemesi bu şekilde önlenir.
  ///
  /// [fallbackId] Firestore doküman kimliğidir; dokümanda `id` alanı yoksa
  /// ürün kimliği olarak kullanılır.
  factory Product.fromJson(Map<String, dynamic> json, {String? fallbackId}) {
    final price = _asDouble(json['price']);
    final rawCost = _asDoubleOrNull(json['costPrice']);
    final rawDiscount = _asDoubleOrNull(json['discountPrice']);
    final rawImage = json['imageUrl'] ?? json['image_url'] ?? json['image'] ?? '';

    return Product(
      id: _asString(json['id'], fallback: fallbackId ?? ''),
      barcode: _asString(json['barcode']),
      name: _asString(json['name']),
      turkishName: _asString(json['turkishName'], fallback: _asString(json['name'])),
      description: _asString(json['description']),
      turkishDescription: _asString(json['turkishDescription']),
      price: price,
      costPrice: rawCost ?? price * 0.6,
      imageUrl: _asString(rawImage).trim(),
      category: _asString(json['category'], fallback: 'General'),
      turkishCategory: _asString(json['turkishCategory'], fallback: 'Genel'),
      // 0 veya negatif indirim, indirim yok anlamına gelir (eski kayıtlar 0 yazmış olabilir).
      discountPrice: (rawDiscount != null && rawDiscount > 0) ? rawDiscount : null,
      stockQuantity: _asIntOrNull(json['stockQuantity']) ?? 10,
      aisleX: _asIntOrNull(json['aisleX']),
      aisleY: _asIntOrNull(json['aisleY']),
      requiresAgeCheck: _asBool(json['requiresAgeCheck']),
      hasSecurityTag: _asBool(json['hasSecurityTag']),
      isWeighted: _asBool(json['isWeighted']),
      unit: _asString(json['unit'], fallback: 'adet'),
      weightGrams: _asIntOrNull(json['weightGrams']),
      itemPluCode: json['itemPluCode']?.toString(),
    );
  }
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

double _asDouble(dynamic value) => _asDoubleOrNull(value) ?? 0.0;

double? _asDoubleOrNull(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final normalized = value.trim().replaceAll(',', '.');
    return double.tryParse(normalized);
  }
  return null;
}

int? _asIntOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool _asBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'evet';
  }
  return false;
}
