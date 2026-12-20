import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/localization_provider.dart';
import '../models/home_category.dart';

class HomeSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String searchQuery;
  final LocalizationProvider localization;
  final bool isDark;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onOpenScanner;

  const HomeSearchBar({
    super.key,
    required this.controller,
    required this.searchQuery,
    required this.localization,
    required this.isDark,
    required this.onChanged,
    required this.onClear,
    required this.onOpenScanner,
  });

  @override
  Widget build(BuildContext context) {
    final isTr = localization.isTurkish;
    final fillColor = isDark ? HomeMarketPalette.searchFillDark : HomeMarketPalette.searchFillLight;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(14),
          border: isDark ? Border.all(color: AppColors.borderDark) : null,
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(
              Icons.search_rounded,
              color: isDark ? AppColors.textMutedDark : const Color(0xFF6B7280),
              size: 21,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: AppColors.textPrimary(isDark),
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  hintText: isTr
                      ? 'Ürün, kategori veya marka ara'
                      : 'Search product, category or brand',
                  hintStyle: GoogleFonts.outfit(
                    fontSize: 13.5,
                    color: isDark ? AppColors.textMutedDark : const Color(0xFF8E95A2),
                  ),
                ),
              ),
            ),
            if (searchQuery.isNotEmpty)
              IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: AppColors.textSecondary(isDark),
                ),
                onPressed: onClear,
                tooltip: isTr ? 'Temizle' : 'Clear',
              ),
            Semantics(
              button: true,
              label: isTr ? 'Barkod Tara' : 'Scan Barcode',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onOpenScanner,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Icon(
                    Icons.qr_code_scanner_rounded,
                    color: isDark ? Colors.white : const Color(0xFF1F2937),
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
