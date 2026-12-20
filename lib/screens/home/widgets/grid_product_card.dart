import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/utils/app_haptics.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../models/product.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/currency_provider.dart';
import '../../../providers/favorites_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../models/home_category.dart';
import 'product_detail_dialog.dart';

class GridProductCard extends StatelessWidget {
  final Product product;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const GridProductCard({
    super.key,
    required this.product,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isTr = localization.isTurkish;
    final prodName = isTr ? product.turkishName : product.name;

    int qtyInCart = 0;
    for (final item in cart.items) {
      if (item.product.id == product.id) {
        qtyInCart = item.quantity;
        break;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFECEEF2),
        ),
        boxShadow: isDark
            ? AppDimensions.cardShadowDark
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => ProductDetailDialog(
              product: product,
              cart: cart,
              localization: localization,
              themeProvider: themeProvider,
            ),
          );
        },
        child: Semantics(
          label: '$prodName, ${product.effectivePrice.toStringAsFixed(2)} TL',
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF151E34)
                              : const Color(0xFFF6F7F8),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: AppCachedImage(
                          imageUrl: product.imageUrl,
                          height: double.infinity,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      if (product.hasDiscount)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF14532D)
                                  : HomeMarketPalette.discountBadgeBg,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'İNDİRİM',
                              style: GoogleFonts.outfit(
                                color: isDark
                                    ? const Color(0xFF86EFAC)
                                    : HomeMarketPalette.discountBadgeText,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Consumer<FavoritesProvider>(
                          builder: (context, favorites, _) {
                            final isFavorite = favorites.isFavorite(product.barcode);
                            return IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black.withValues(alpha: 0.35),
                                foregroundColor: isFavorite ? Colors.redAccent : Colors.white,
                                padding: const EdgeInsets.all(5),
                                minimumSize: const Size(28, 28),
                              ),
                              iconSize: 15,
                              tooltip: isFavorite
                                  ? localization.translate('remove_from_favorites')
                                  : localization.translate('add_to_favorites'),
                              icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                              onPressed: () => favorites.toggle(product),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: Semantics(
                          button: true,
                          label: '$prodName ${isTr ? 'sepete ekle' : 'add to cart'}',
                          child: GestureDetector(
                            onTap: () {
                              AppHaptics.buttonTap();
                              final added = cart.addItem(product);
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: added
                                      ? HomeMarketPalette.brandOrange
                                      : AppColors.error,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppDimensions.borderRadiusMd,
                                  ),
                                  content: Text(
                                    added
                                        ? '$prodName ${localization.translate('scan_success')}'
                                        : (isTr ? 'Yetersiz stok!' : 'Insufficient stock!'),
                                    style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.cardDark : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: HomeMarketPalette.brandOrange.withValues(alpha: 0.75),
                                  width: 1.3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: qtyInCart > 0
                                  ? Text(
                                      '$qtyInCart',
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: HomeMarketPalette.brandOrange,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.add_rounded,
                                      size: 20,
                                      color: HomeMarketPalette.brandOrange,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  prodName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isTr ? product.turkishCategory : product.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (product.hasDiscount)
                        Text(
                          CurrencyProvider.formatFromContext(context, product.price),
                          style: GoogleFonts.outfit(
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.textMuted(isDark),
                            fontSize: 11,
                          ),
                        ),
                      Text(
                        CurrencyProvider.formatFromContext(context, product.effectivePrice),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
