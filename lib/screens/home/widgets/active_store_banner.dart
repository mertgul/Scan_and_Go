import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../store_selection_screen.dart';

class ActiveStoreBanner extends StatelessWidget {
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const ActiveStoreBanner({
    super.key,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;

    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final activeStore = cart.activeStore;
        final isCatalog = cart.isCatalogMode;

        final Color statusColor = activeStore == null
            ? AppColors.error
            : isCatalog
                ? AppColors.warning
                : AppColors.primary(isDark);

        final storeStatusDesc = activeStore == null
            ? (localization.isTurkish
                ? 'Aktif Şube Seçilmedi. Konum bazlı fiyat ve stok yüklemek için tıklayın.'
                : 'No Store Selected. Tap to select store and load prices.')
            : '${activeStore.name}. ${isCatalog ? (localization.isTurkish ? "Katalog Modu" : "Catalog Mode") : (localization.isTurkish ? "Alışveriş Modu" : "Shopping Mode")}';

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
          child: Semantics(
            container: true,
            label: storeStatusDesc,
            child: Container(
              padding: AppDimensions.paddingAll12,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: isDark ? 0.15 : 0.08),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.3),
                ),
                borderRadius: AppDimensions.borderRadiusLg,
              ),
              child: Row(
                children: [
                  Icon(
                    activeStore == null
                        ? Icons.location_off_outlined
                        : isCatalog
                            ? Icons.menu_book_outlined
                            : Icons.storefront,
                    color: statusColor,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeStore == null
                              ? (localization.isTurkish ? 'Aktif Şube Seçilmedi' : 'No Store Selected')
                              : activeStore.name,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activeStore == null
                              ? (localization.isTurkish
                                  ? 'Konum bazlı fiyat ve stok yüklemek için tıklayın.'
                                  : 'Tap to select store and load prices.')
                              : isCatalog
                                  ? (localization.isTurkish
                                      ? 'Katalog Modu (Sadece Ürün İnceleme)'
                                      : 'Catalog Mode (Read-Only)')
                                  : (localization.isTurkish
                                      ? 'Alışveriş Modu (Taramaya Hazır)'
                                      : 'Shopping Mode (Ready to Scan)'),
                          style: AppTypography.caption(isDark),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: activeStore == null
                        ? (localization.isTurkish ? 'Şube seçin' : 'Select store')
                        : (localization.isTurkish ? 'Aktif şubeyi değiştirin' : 'Change active store'),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: statusColor,
                        foregroundColor: isCatalog && isDark ? AppColors.surfaceDark : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: AppDimensions.borderRadiusMd),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const StoreSelectionScreen()),
                        );
                      },
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          activeStore == null
                              ? (localization.isTurkish ? 'Şube Seç' : 'Select')
                              : (localization.isTurkish ? 'Değiştir' : 'Change'),
                          style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
