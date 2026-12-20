import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/market_screen_palettes.dart';
import '../../payment_screen.dart';
import 'promo_code_form.dart';

class CartSummary extends StatelessWidget {
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final double? customSubtotal;
  final double? customSavings;
  final double? customTax;
  final double? customTotal;
  final VoidCallback? onCheckout;

  const CartSummary({
    super.key,
    required this.cart,
    required this.localization,
    required this.themeProvider,
    this.customSubtotal,
    this.customSavings,
    this.customTax,
    this.customTotal,
    this.onCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final currency = Provider.of<CurrencyProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final subtotalVal = customSubtotal ?? cart.subtotal;
    final savingsVal = customSavings ?? cart.totalSavings;
    final taxVal = customTax ?? cart.tax;
    final totalVal = customTotal ?? cart.total;

    return Container(
      padding: AppDimensions.paddingAll20,
      decoration: BoxDecoration(
        color: MarketScreenPalettes.cardBg(isDark),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: MarketScreenPalettes.cardBorder(isDark)),
        ),
      ),
      child: Column(
        children: [
          PromoCodeForm(
            cart: cart,
            localization: localization,
            themeProvider: themeProvider,
          ),
          const SizedBox(height: 16),
          Semantics(
            label: '${localization.translate('subtotal')}: ${currency.format(subtotalVal)}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    localization.translate('subtotal'),
                    style: GoogleFonts.outfit(color: AppColors.textSecondary(isDark), fontSize: 14),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    currency.format(subtotalVal),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                      color: AppColors.textPrimary(isDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (savingsVal > 0) ...[
            const SizedBox(height: 8),
            Semantics(
              label: '${localization.translate('discount')}: -${currency.format(savingsVal)}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      localization.translate('discount'),
                      style: GoogleFonts.outfit(color: AppColors.success, fontSize: 14),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '-${currency.format(savingsVal)}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        color: AppColors.success,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Semantics(
            label: '${localization.translate('tax')}: ${currency.format(taxVal)}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    localization.translate('tax'),
                    style: GoogleFonts.outfit(color: AppColors.textSecondary(isDark), fontSize: 14),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    currency.format(taxVal),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                      color: AppColors.textPrimary(isDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 20, color: AppColors.border(isDark)),
          Semantics(
            label: '${localization.translate('total')}: ${currency.format(totalVal)}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    localization.translate('total'),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: AppColors.textPrimary(isDark),
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    currency.format(totalVal),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      color: MarketScreenPalettes.cart.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: Semantics(
              button: true,
              label: '${localization.translate('checkout')}, ${localization.translate('total')}: ${currency.format(totalVal)}',
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: MarketScreenPalettes.cart.accent,
                  foregroundColor: Colors.white,
                  padding: AppDimensions.paddingV16,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: onCheckout ?? () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const PaymentScreen()),
                  );
                },
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    localization.translate('checkout'),
                    style: AppTypography.buttonText(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
