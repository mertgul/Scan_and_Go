import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../checklist/shopping_checklist_screen.dart';
import '../../store_selection_screen.dart';
import '../models/home_category.dart';

class HomeHeader extends StatelessWidget {
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const HomeHeader({
    super.key,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    return Consumer<CartProvider>(
      builder: (context, cart, _) {
        final activeStore = cart.activeStore;
        final isCatalog = cart.isCatalogMode;

        final String locationTitle = activeStore != null
            ? activeStore.name
            : (isTr ? 'Şube Seçin' : 'Select Store');
        final String locationSubtitle = activeStore != null
            ? '${activeStore.address}${isCatalog ? (isTr ? ' · Katalog' : ' · Catalog') : ''}'
            : (isTr
                ? 'Konum bazlı fiyat ve stok için dokunun'
                : 'Tap to pick your nearby branch');

        return Container(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Üst marka şeridi + kompakt hızlı aksiyonlar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            'Scan&Go',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: HomeMarketPalette.brandOrange,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isTr ? 'Sanal Market' : 'Smart Market',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: HomeMarketPalette.brandOrange.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: isTr ? 'Alışveriş Listem' : 'Shopping List',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.checklist_rtl_rounded,
                          size: 20,
                          color: isDark ? Colors.grey.shade300 : const Color(0xFF475569),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ShoppingChecklistScreen(),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        tooltip: isTr ? 'Tema Değiştir' : 'Toggle Theme',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                          size: 20,
                          color: isDark ? Colors.amber : const Color(0xFF475569),
                        ),
                        onPressed: () => themeProvider.toggleTheme(),
                      ),
                      GestureDetector(
                        onTap: () => localization.toggleLanguage(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark ? AppColors.borderDark : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            isTr ? 'TR' : 'EN',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: HomeMarketPalette.brandOrange,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Görseldeki konum / şube seçici satırı
              Semantics(
                button: true,
                label: '$locationTitle, $locationSubtitle',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const StoreSelectionScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: HomeMarketPalette.brandOrange,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                locationTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              Text(
                                locationSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textSecondary(isDark),
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
