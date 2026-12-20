import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/market_screen_palettes.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../models/product.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/favorites_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../models/home_category.dart';
import 'product_detail_location_card.dart';

class ProductDetailDialog extends StatelessWidget {
  final Product product;
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const ProductDetailDialog({
    super.key,
    required this.product,
    required this.cart,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final isDark = themeProvider.isDarkMode;

    return Dialog(
      backgroundColor: MarketScreenPalettes.cardBg(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: MarketScreenPalettes.cardBorder(isDark)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                AppCachedImage(
                  imageUrl: product.imageUrl,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Row(
                    children: [
                      Consumer<FavoritesProvider>(
                        builder: (context, favorites, _) {
                          final isFavorite = favorites.isFavorite(product.barcode);
                          return Semantics(
                            button: true,
                            label: isFavorite
                                ? localization.translate('remove_from_favorites')
                                : localization.translate('add_to_favorites'),
                            child: IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black.withValues(alpha: 0.5),
                                foregroundColor: isFavorite ? Colors.redAccent : Colors.white,
                              ),
                              icon: Icon(
                                isFavorite ? Icons.favorite : Icons.favorite_border,
                              ),
                              onPressed: () async {
                                final isNowFavorite = await favorites.toggle(product);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(milliseconds: 1400),
                                    content: Text(
                                      isNowFavorite
                                          ? localization.translate('favorite_added')
                                          : localization.translate('favorite_removed'),
                                      style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: localization.isTurkish ? 'Kapat' : 'Close',
                        child: IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: 0.5),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (product.hasDiscount)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF14532D)
                            : HomeMarketPalette.discountBadgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        product.price > 0
                            ? '%${((product.savings / product.price) * 100).round()} İNDİRİM'
                            : 'İNDİRİM',
                        style: GoogleFonts.outfit(
                          color: isDark
                              ? const Color(0xFF86EFAC)
                              : HomeMarketPalette.discountBadgeText,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      localization.isTurkish ? product.turkishCategory : product.category,
                      style: GoogleFonts.outfit(
                        color: primaryColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          localization.isTurkish ? product.turkishName : product.name,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: isDark ? Colors.white : Colors.blueGrey.shade900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${localization.isTurkish ? 'Stok: ' : 'Stock: '}${product.stockQuantity}',
                          style: GoogleFonts.outfit(
                            color: product.stockQuantity > 5
                                ? Colors.green
                                : (product.stockQuantity > 0 ? Colors.amber.shade700 : Colors.red),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localization.isTurkish ? product.turkishDescription : product.description,
                    style: GoogleFonts.outfit(
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ProductDetailLocationCard(
                    product: product,
                    localization: localization,
                    isDark: isDark,
                    primaryColor: primaryColor,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (product.hasDiscount) ...[
                                Text(
                                  '${product.discountPrice!.toStringAsFixed(2)} TL',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFEF4444),
                                    fontSize: 22,
                                  ),
                                ),
                                Text(
                                  '${product.price.toStringAsFixed(2)} TL',
                                  style: GoogleFonts.outfit(
                                    decoration: TextDecoration.lineThrough,
                                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                                    fontSize: 14,
                                  ),
                                ),
                              ] else
                                Text(
                                  '${product.price.toStringAsFixed(2)} TL',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 22,
                                    color: isDark ? Colors.white : Colors.blueGrey.shade900,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Semantics(
                        button: true,
                        label: '${localization.isTurkish ? product.turkishName : product.name} ${localization.isTurkish ? 'sepete ekle' : 'add to cart'}',
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HomeMarketPalette.brandOrange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.add_shopping_cart, size: 19),
                          label: Text(
                            localization.isTurkish ? 'Sepete Ekle' : 'Add to Cart',
                            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                          ),
                          onPressed: () {
                            final added = cart.addItem(product);
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: added
                                    ? HomeMarketPalette.brandOrange
                                    : AppColors.error,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                content: Text(
                                  added
                                      ? '${localization.isTurkish ? product.turkishName : product.name} ${localization.translate('scan_success')}'
                                      : (localization.isTurkish ? 'Yetersiz stok!' : 'Insufficient stock!'),
                                  style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                                ),
                                duration: const Duration(milliseconds: 1500),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
