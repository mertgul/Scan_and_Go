import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/localization_provider.dart';
import '../models/home_category.dart';

class MoneyLoyaltyBanner extends StatelessWidget {
  final LocalizationProvider localization;
  final bool isDark;
  final int loyaltyPoints;
  final VoidCallback onTap;

  const MoneyLoyaltyBanner({
    super.key,
    required this.localization,
    required this.isDark,
    required this.loyaltyPoints,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isTr = localization.isTurkish;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Material(
        color: isDark
            ? HomeMarketPalette.moneyBannerBgDark
            : HomeMarketPalette.moneyBannerBgLight,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 40,
                  decoration: BoxDecoration(
                    color: HomeMarketPalette.moneyPurple,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'money',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              isTr
                                  ? 'Money ile daha avantajlı'
                                  : 'More value with Money',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : HomeMarketPalette.moneyTextLight,
                              ),
                            ),
                          ),
                          if (loyaltyPoints > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: HomeMarketPalette.moneyPurple.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$loyaltyPoints P',
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFFD8B4FE)
                                      : HomeMarketPalette.moneyPurple,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isTr
                            ? 'Sana özel fırsatları keşfet, alışverişin kazanca dönüşsün.'
                            : 'Discover personalized deals and earn rewards on every shop.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          height: 1.25,
                          color: isDark
                              ? AppColors.textSecondaryDark
                              : HomeMarketPalette.moneySubtextLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: isDark ? Colors.white70 : HomeMarketPalette.moneyPurple,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
