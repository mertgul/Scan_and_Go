import 'dart:math';
import '../models/product.dart';

class DetectedObject {
  final Product product;
  final double confidence;

  DetectedObject({
    required this.product,
    required this.confidence,
  });
}

class ObjectDetectionService {
  /// Simulates running object detection on camera image frame.
  /// If [mockTag] is provided, it prioritizes that tag.
  static Future<List<DetectedObject>> detectObjects({String? mockTag}) async {
    await Future.delayed(const Duration(milliseconds: 1200)); // Simulate inference delay

    final allItems = _getWeightedProducts();
    
    if (mockTag != null) {
      final selected = allItems.firstWhere(
        (item) => item.id == mockTag, 
        orElse: () => allItems.first,
      );
      
      final others = allItems.where((item) => item.id != selected.id).toList();
      final random = Random();

      // Return high confidence for selected, and low for others
      return [
        DetectedObject(product: selected, confidence: 0.88 + random.nextDouble() * 0.08),
        DetectedObject(product: others[0], confidence: 0.05 + random.nextDouble() * 0.03),
        DetectedObject(product: others[1], confidence: 0.02 + random.nextDouble() * 0.02),
      ];
    }

    // Default random detection result
    final random = Random();
    final item1 = allItems[random.nextInt(allItems.length)];
    final remaining = allItems.where((item) => item.id != item1.id).toList();
    final item2 = remaining[random.nextInt(remaining.length)];
    final item3 = remaining.firstWhere((item) => item.id != item2.id);

    return [
      DetectedObject(product: item1, confidence: 0.75 + random.nextDouble() * 0.15),
      DetectedObject(product: item2, confidence: 0.08 + random.nextDouble() * 0.08),
      DetectedObject(product: item3, confidence: 0.02 + random.nextDouble() * 0.03),
    ];
  }

  static List<Product> _getWeightedProducts() {
    return [
      Product(
        id: 'apple',
        barcode: '9990000000001',
        name: 'Amasya Apple',
        turkishName: 'Amasya Elması',
        description: 'Crispy and delicious locally grown Amasya apples.',
        turkishDescription: 'Çıtır çıtır, lezzetli ve yerli üretim Amasya elması.',
        price: 40.0, // TL per kg
        costPrice: 24.0,
        imageUrl: 'https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=400',
        category: 'Produce',
        turkishCategory: 'Meyve & Sebze',
      ),
      Product(
        id: 'tomato',
        barcode: '9990000000002',
        name: 'Bunch Tomato',
        turkishName: 'Salkım Domates',
        description: 'Fresh and juicy tomatoes directly from the greenhouse.',
        turkishDescription: 'Seralardan doğrudan gelen taze ve sulu salkım domates.',
        price: 50.0, // TL per kg
        costPrice: 30.0,
        imageUrl: 'https://images.unsplash.com/photo-1595855759920-86582396756a?w=400',
        category: 'Produce',
        turkishCategory: 'Meyve & Sebze',
      ),
      Product(
        id: 'cucumber',
        barcode: '9990000000003',
        name: 'Cengelköy Cucumber',
        turkishName: 'Çengelköy Salatalığı',
        description: 'Fragrant and crispy local Cengelköy cucumbers.',
        turkishDescription: 'Kokulu, çıtır ve yerli Çengelköy badem salatalığı.',
        price: 35.0, // TL per kg
        costPrice: 21.0,
        imageUrl: 'https://images.unsplash.com/photo-1449300079323-02e209d9d3a6?w=400',
        category: 'Produce',
        turkishCategory: 'Meyve & Sebze',
      ),
      Product(
        id: 'banana',
        barcode: '9990000000004',
        name: 'Fresh Banana',
        turkishName: 'Yerli Anamur Muzu',
        description: 'Sweet and nutritious local Anamur bananas.',
        turkishDescription: 'Yerli üretim, tatlı ve besleyici Anamur muzu.',
        price: 80.0, // TL per kg
        costPrice: 48.0,
        imageUrl: 'https://images.unsplash.com/photo-1571771894821-ce9b6c11b08e?w=400',
        category: 'Produce',
        turkishCategory: 'Meyve & Sebze',
      ),
      Product(
        id: 'simit',
        barcode: '9990000000005',
        name: 'Hot Simit',
        turkishName: 'Sıcak Sokak Simiti',
        description: 'Crispy Turkish bagel covered with sesame seeds, baked fresh.',
        turkishDescription: 'Bol susamlı, çıtır ve odun ateşinde pişmiş sıcak sokak simiti.',
        price: 15.0, // TL per piece
        costPrice: 8.0,
        imageUrl: 'https://images.unsplash.com/photo-1509440159596-0249088772ff?w=400',
        category: 'Bakery',
        turkishCategory: 'Unlu Mamuller',
      ),
    ];
  }
}
