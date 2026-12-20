import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';
import '../../../models/product.dart';
import 'recommendation_card.dart';

class CartRecommendationCarousel extends StatelessWidget {
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const CartRecommendationCarousel({
    super.key,
    required this.cart,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = themeProvider.isDarkMode;

    // Evaluate what is in the cart
    final cartBarcodes = cart.items.map((item) => item.product.barcode).toSet();
    final hasCoffee = cartBarcodes.contains('8690757001233');
    final hasSnacks = cart.items.any((item) =>
        item.product.category.toLowerCase() == 'snacks' ||
        item.product.turkishCategory == 'Atıştırmalık');

    // Recommendation list
    final List<Map<String, dynamic>> recommendations = [];

    // Rule 1: Coffee filter paper recommendation
    if (hasCoffee && !cartBarcodes.contains('8690504033325')) {
      final p = DatabaseService.getProductByBarcode('8690504033325');
      if (p != null && cart.isProductInStore(p)) {
        recommendations.add({
          'product': cart.getStoreProduct(p),
          'reason': localization.translate('suggested_for_coffee_discount'),
        });
      }
    }

    // Rule 2: Milk recommendation if coffee is present
    if (hasCoffee && !cartBarcodes.contains('8680131410214')) {
      final p = DatabaseService.getProductByBarcode('8680131410214');
      if (p != null && cart.isProductInStore(p)) {
        recommendations.add({
          'product': cart.getStoreProduct(p),
          'reason': localization.translate('suggested_for_coffee'),
        });
      }
    }

    // Rule 3: Beverages with snacks
    if (hasSnacks) {
      if (!cartBarcodes.contains('8691707000128')) {
        final p = DatabaseService.getProductByBarcode('8691707000128');
        if (p != null && cart.isProductInStore(p)) {
          recommendations.add({
            'product': cart.getStoreProduct(p),
            'reason': localization.isTurkish ? 'Atıştırmalıklarınızla iyi gider!' : 'Pairs well with your snacks!',
          });
        }
      }
      if (!cartBarcodes.contains('8690576001009') && recommendations.length < 3) {
        final p = DatabaseService.getProductByBarcode('8690576001009');
        if (p != null && cart.isProductInStore(p)) {
          recommendations.add({
            'product': cart.getStoreProduct(p),
            'reason': localization.isTurkish ? 'Ferahlatan buz gibi bir Cola?' : 'A refreshing cold Cola?',
          });
        }
      }
    }

    // General fallback: popular discounted items if recommendations are empty
    if (recommendations.isEmpty) {
      final discounted = DatabaseService.getDiscountedProducts();
      for (var p in discounted) {
        if (!cartBarcodes.contains(p.barcode) && cart.isProductInStore(p)) {
          recommendations.add({
            'product': cart.getStoreProduct(p),
            'reason': localization.isTurkish ? 'Günün Fırsat Ürünü!' : 'Today\'s Special Offer!',
          });
        }
        if (recommendations.length >= 3) break;
      }
    }

    if (recommendations.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
          child: Text(
            localization.translate('recommendations_title'),
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.blueGrey.shade900,
            ),
          ),
        ),
        SizedBox(
          height: 175,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: recommendations.length,
            itemBuilder: (context, index) {
              final item = recommendations[index];
              final Product product = item['product'];
              final String reason = item['reason'];

              return RecommendationCard(
                product: product,
                reason: reason,
                cart: cart,
                localization: localization,
                themeProvider: themeProvider,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
