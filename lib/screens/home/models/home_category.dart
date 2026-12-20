import 'package:flutter/material.dart';
import '../../../models/product.dart';

/// Görseldeki sıcak turuncu market temasına özel renk sabitleri.
/// Ana tasarım tokenları (`AppColors`) testler ve diğer modüller için korunur.
abstract class HomeMarketPalette {
  static const Color brandOrange = Color(0xFFFF6B00);
  static const Color brandOrangeSoft = Color(0xFFFFF1E6);
  static const Color heroCream = Color(0xFFFDF0E6);
  static const Color heroCreamEnd = Color(0xFFFBE3D1);
  static const Color heroLabelBrown = Color(0xFF9A5016);
  static const Color heroTitleDark = Color(0xFF1F160F);
  static const Color heroSubtext = Color(0xFF6E5746);

  static const Color searchFillLight = Color(0xFFF4F5F7);
  static const Color searchFillDark = Color(0xFF1C2541);

  static const Color discountBadgeBg = Color(0xFFE7F6EC);
  static const Color discountBadgeText = Color(0xFF15803D);

  static const Color moneyBannerBgLight = Color(0xFFF3EEFA);
  static const Color moneyBannerBgDark = Color(0xFF261E38);
  static const Color moneyPurple = Color(0xFF5E2D91);
  static const Color moneyTextLight = Color(0xFF3E1F63);
  static const Color moneySubtextLight = Color(0xFF6B5884);
}

/// Ana sayfa ve Kategoriler ekranı için kategori modeli.
class HomeCategory {
  final String id;
  final String titleTr;
  final String titleEn;
  final String imageUrl;
  final Color pastelColor;
  final Color darkPastelColor;
  final IconData fallbackIcon;
  final Color iconColor;
  final List<String> matchKeywords;

  const HomeCategory({
    required this.id,
    required this.titleTr,
    required this.titleEn,
    required this.imageUrl,
    required this.pastelColor,
    required this.darkPastelColor,
    required this.fallbackIcon,
    required this.iconColor,
    required this.matchKeywords,
  });

  String title(bool isTurkish) => isTurkish ? titleTr : titleEn;

  bool matchesProduct(Product product) {
    final haystack = '${product.category} ${product.turkishCategory} ${product.name} ${product.turkishName}'.toLowerCase();
    for (final keyword in matchKeywords) {
      if (haystack.contains(keyword.toLowerCase())) {
        return true;
      }
    }
    return false;
  }
}

const List<HomeCategory> homeCategories = [
  HomeCategory(
    id: 'produce',
    titleTr: 'Meyve & Sebze',
    titleEn: 'Fruits & Veg',
    imageUrl: 'https://images.unsplash.com/photo-1610832958506-aa56368176cf?w=300&q=80',
    pastelColor: Color(0xFFF6EFEA),
    darkPastelColor: Color(0xFF28221E),
    fallbackIcon: Icons.eco_outlined,
    iconColor: Color(0xFF16A34A),
    matchKeywords: ['produce', 'manav', 'meyve', 'sebze', 'fruit', 'veg', 'elma', 'domates', 'salatalık', 'muz'],
  ),
  HomeCategory(
    id: 'dairy',
    titleTr: 'Süt & Kahvaltı',
    titleEn: 'Dairy & Breakfast',
    imageUrl: 'https://images.unsplash.com/photo-1550583724-b2692b85b150?w=300&q=80',
    pastelColor: Color(0xFFEAF1F7),
    darkPastelColor: Color(0xFF1B2736),
    fallbackIcon: Icons.egg_alt_outlined,
    iconColor: Color(0xFF2563EB),
    matchKeywords: ['dairy', 'breakfast', 'süt', 'kahvaltı', 'peynir', 'tereyağ', 'yoğurt', 'nutella', 'bal'],
  ),
  HomeCategory(
    id: 'meat',
    titleTr: 'Et & Tavuk',
    titleEn: 'Meat & Poultry',
    imageUrl: 'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=300&q=80',
    pastelColor: Color(0xFFF6ECEA),
    darkPastelColor: Color(0xFF2C1E1E),
    fallbackIcon: Icons.set_meal_outlined,
    iconColor: Color(0xFFDC2626),
    matchKeywords: ['meat', 'poultry', 'et', 'tavuk', 'balık', 'şarküteri', 'sucuk', 'kıyma'],
  ),
  HomeCategory(
    id: 'bakery',
    titleTr: 'Fırından',
    titleEn: 'Bakery',
    imageUrl: 'https://images.unsplash.com/photo-1509440159596-0249088772ff?w=300&q=80',
    pastelColor: Color(0xFFF6F0E6),
    darkPastelColor: Color(0xFF2A241A),
    fallbackIcon: Icons.bakery_dining_outlined,
    iconColor: Color(0xFFD97706),
    matchKeywords: ['bakery', 'fırın', 'ekmek', 'unlu', 'poğaça', 'kruvasan', 'toast'],
  ),
  HomeCategory(
    id: 'snacks',
    titleTr: 'Atıştırmalık',
    titleEn: 'Snacks',
    imageUrl: 'https://images.unsplash.com/photo-1621939514649-280e2ee25f60?w=300&q=80',
    pastelColor: Color(0xFFF3ECEA),
    darkPastelColor: Color(0xFF271E1D),
    fallbackIcon: Icons.cookie_outlined,
    iconColor: Color(0xFFEA580C),
    matchKeywords: ['snack', 'atıştırmalık', 'çikolata', 'gofret', 'bisküvi', 'cips', 'kraker'],
  ),
  HomeCategory(
    id: 'beverages',
    titleTr: 'İçecek',
    titleEn: 'Beverages',
    imageUrl: 'https://images.unsplash.com/photo-1556881286-fc6915169721?w=300&q=80',
    pastelColor: Color(0xFFF5F2E6),
    darkPastelColor: Color(0xFF282519),
    fallbackIcon: Icons.local_drink_outlined,
    iconColor: Color(0xFFF59E0B),
    matchKeywords: ['beverage', 'drink', 'içecek', 'su', 'kahve', 'çay', 'cola', 'ayran', 'meyve suyu'],
  ),
  HomeCategory(
    id: 'cleaning',
    titleTr: 'Temizlik',
    titleEn: 'Cleaning',
    imageUrl: 'https://images.unsplash.com/photo-1585421514738-01798e348b17?w=300&q=80',
    pastelColor: Color(0xFFE8F3F1),
    darkPastelColor: Color(0xFF172927),
    fallbackIcon: Icons.cleaning_services_outlined,
    iconColor: Color(0xFF0D9488),
    matchKeywords: ['clean', 'temizlik', 'deterjan', 'çamaşır', 'bulaşık', 'kağıt'],
  ),
  HomeCategory(
    id: 'personal_care',
    titleTr: 'Kişisel Bakım',
    titleEn: 'Personal Care',
    imageUrl: 'https://images.unsplash.com/photo-1556228720-195a672e8a03?w=300&q=80',
    pastelColor: Color(0xFFEFEBF4),
    darkPastelColor: Color(0xFF231D2D),
    fallbackIcon: Icons.spa_outlined,
    iconColor: Color(0xFF7C3AED),
    matchKeywords: ['personal', 'care', 'kişisel bakım', 'sabun', 'şampuan', 'bakım', 'kozmetik'],
  ),
];
