import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../models/cart_item.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/market_screen_palettes.dart';
import '../../../core/utils/app_haptics.dart';

class CartItemTile extends StatelessWidget {
  final CartItem item;
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;
  final VoidCallback? onDecrement;
  /// Grup sepetinde ürünü ekleyen üyenin adı (varsa).
  final String? addedByName;

  const CartItemTile({
    super.key,
    required this.item,
    required this.cart,
    required this.localization,
    required this.themeProvider,
    this.onAdd,
    this.onRemove,
    this.onDecrement,
    this.addedByName,
  });

  @override
  Widget build(BuildContext context) {
    final currency = Provider.of<CurrencyProvider>(context);
    final isDark = themeProvider.isDarkMode;

    return Dismissible(
      key: Key(item.product.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.85),
          borderRadius: AppDimensions.borderRadiusLg,
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
      ),
      onDismissed: (direction) {
        if (onRemove != null) {
          onRemove!();
        } else {
          cart.removeItem(item.product);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${localization.isTurkish ? item.product.turkishName : item.product.name} sepetten çıkarıldı.',
              style: GoogleFonts.outfit(),
            ),
            action: SnackBarAction(
              label: localization.isTurkish ? 'Geri Al' : 'Undo',
              textColor: AppColors.primary(isDark),
              onPressed: () {
                if (onAdd != null) {
                  onAdd!();
                } else {
                  cart.addItem(item.product);
                  cart.updateQuantity(item.product, item.quantity);
                }
              },
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: MarketScreenPalettes.cardBg(isDark),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: MarketScreenPalettes.cardBorder(isDark),
          ),
        ),
        child: Semantics(
          label: '${localization.isTurkish ? item.product.turkishName : item.product.name}. ${localization.isTurkish ? 'Adet' : 'Qty'}: ${item.quantity}. ${localization.isTurkish ? 'Toplam' : 'Total'}: ${currency.format(item.totalEffectivePrice)}',
          child: Row(
            children: [
              AppCachedImage(
                imageUrl: item.product.imageUrl,
                width: 70,
                height: 70,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localization.isTurkish ? item.product.turkishName : item.product.name,
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          if (item.product.hasDiscount) ...[
                            Text(
                              currency.format(item.product.discountPrice!),
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                color: AppColors.error,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              currency.format(item.product.price),
                              style: GoogleFonts.outfit(
                                decoration: TextDecoration.lineThrough,
                                color: AppColors.textMuted(isDark),
                                fontSize: 11,
                              ),
                            ),
                          ] else
                            Text(
                              currency.format(item.product.price),
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (addedByName != null && addedByName!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${localization.translate('added_by')}: $addedByName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 10.5,
                            color: AppColors.textMuted(isDark),
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${localization.isTurkish ? 'Toplam: ' : 'Total: '}${currency.format(item.totalEffectivePrice)}',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.textSecondary(isDark),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: MarketScreenPalettes.cart.softBg(isDark),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: MarketScreenPalettes.cart.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: '${localization.isTurkish ? item.product.turkishName : item.product.name} ${localization.isTurkish ? 'adet azalt' : 'decrease quantity'}',
                      child: IconButton(
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.remove, size: 16, color: MarketScreenPalettes.cart.accent),
                        onPressed: () {
                          AppHaptics.buttonTap();
                          if (onDecrement != null) {
                            onDecrement!();
                          } else {
                            cart.decrementItem(item.product);
                          }
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Text(
                        item.quantity.toString(),
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: MarketScreenPalettes.cart.chipText(isDark),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: '${localization.isTurkish ? item.product.turkishName : item.product.name} ${localization.isTurkish ? 'adet artır' : 'increase quantity'}',
                      child: IconButton(
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.add, size: 16, color: MarketScreenPalettes.cart.accent),
                        onPressed: () {
                          AppHaptics.buttonTap();
                          if (onAdd != null) {
                            onAdd!();
                          } else {
                            final added = cart.addItem(item.product);
                            if (!added) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.error,
                                  content: Text(
                                    localization.isTurkish ? 'Yetersiz stok!' : 'Insufficient stock!',
                                    style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
