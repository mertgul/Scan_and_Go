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
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../models/home_category.dart';
import 'product_detail_dialog.dart';

class HorizontalProductCard extends StatelessWidget {
  final Product product;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final double? cardWidth;

  const HorizontalProductCard({
    super.key,
    required this.product,
    required this.localization,
    required this.themeProvider,
    this.cardWidth,
  });

  String _unitSubtitle(bool isTr) {
    if (product.weightGrams != null && product.weightGrams! > 0) {
      if (product.weightGrams! >= 1000) {
        final kg = product.weightGrams! / 1000;
        return '${kg == kg.roundToDouble() ? kg.toInt() : kg} kg';
      }
      return '${product.weightGrams} g';
    }
    if (product.isWeighted) {
      return '1 ${product.unit}';
    }
    return isTr ? product.turkishCategory : product.category;
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTr = localization.isTurkish;
    final prodName = isTr ? product.turkishName : product.name;
    final discountPct = product.hasDiscount && product.price > 0
        ? ((product.savings / product.price) * 100).round()
        : 0;

    int qtyInCart = 0;
    for (final item in cart.items) {
      if (item.product.id == product.id) {
        qtyInCart = item.quantity;
        break;
      }
    }

    return Container(
      width: cardWidth ?? 168,
      margin: const EdgeInsets.only(right: 12, top: 4, bottom: 4),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                // Ürün görseli + sol üst yeşil indirim rozeti + sağ alt turuncu + butonu
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      height: 114,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF151E34)
                            : const Color(0xFFF6F7F8),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AppCachedImage(
                        imageUrl: product.imageUrl,
                        height: 114,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    if (product.hasDiscount && discountPct > 0)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF14532D)
                                : HomeMarketPalette.discountBadgeBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '%$discountPct',
                            style: GoogleFonts.outfit(
                              color: isDark
                                  ? const Color(0xFF86EFAC)
                                  : HomeMarketPalette.discountBadgeText,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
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
                const SizedBox(height: 10),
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
                  _unitSubtitle(isTr),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 8),
                if (product.hasDiscount) ...[
                  Text(
                    CurrencyProvider.formatFromContext(context, product.price),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      decoration: TextDecoration.lineThrough,
                      fontSize: 11.5,
                      color: AppColors.textMuted(isDark),
                    ),
                  ),
                  const SizedBox(height: 1),
                ] else
                  const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyProvider.formatFromContext(context, product.effectivePrice),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: AppColors.textPrimary(isDark),
                    ),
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
