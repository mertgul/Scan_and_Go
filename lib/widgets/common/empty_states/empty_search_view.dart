import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';

class EmptySearchView extends StatelessWidget {
  final String searchQuery;
  final ValueChanged<String>? onCategorySelected;

  const EmptySearchView({
    super.key,
    required this.searchQuery,
    this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    // Rich categories with icons
    final categories = [
      {'name': isTr ? 'Atıştırmalık' : 'Snacks', 'icon': '🍫'},
      {'name': isTr ? 'İçecekler' : 'Beverages', 'icon': '🥤'},
      {'name': isTr ? 'Süt & Kahvaltılık' : 'Dairy', 'icon': '🧀'},
      {'name': isTr ? 'Fırın & Ekmek' : 'Bakery', 'icon': '🥖'},
      {'name': isTr ? 'Meyve & Sebze' : 'Produce', 'icon': '🍎'},
      {'name': isTr ? 'Kişisel Bakım' : 'Personal Care', 'icon': '🧴'},
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Illustrated Magnifying Glass with Radar Glow
            _SearchVectorIllustration(isDark: isDark),
            const SizedBox(height: 24),

            // Title
            Text(
              localization.translate('empty_search_title'),
              style: GoogleFonts.outfit(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),

            // Explanatory query subtext
            Text.rich(
              TextSpan(
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                  height: 1.4,
                ),
                children: [
                  TextSpan(
                    text: '“$searchQuery” ',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  TextSpan(
                    text: localization.translate('empty_search_subtitle'),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Smart Category Suggestion Chips
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: categories.map((cat) {
                final categoryName = cat['name']!;
                final emoji = cat['icon']!;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    onTap: () {
                      AppHaptics.selection();
                      onCategorySelected?.call(categoryName);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.cardDark
                            : AppColors.primaryLight.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.primaryLight.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(emoji, style: const TextStyle(fontSize: 15)),
                          const SizedBox(width: 8),
                          Text(
                            categoryName,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.primaryDark
                                  : AppColors.primaryLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchVectorIllustration extends StatelessWidget {
  final bool isDark;

  const _SearchVectorIllustration({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;
    final secondary = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    return SizedBox(
      width: 140,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ambient soft pulse halo
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  primary.withValues(alpha: isDark ? 0.22 : 0.12),
                  primary.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          // Custom Painted Vector Magnifier & Radar
          CustomPaint(
            size: const Size(100, 100),
            painter: _ModernSearchPainter(
              primaryColor: primary,
              accentColor: secondary,
              isDark: isDark,
            ),
          ),
          // Floating Question Mark / Sparkle
          Positioned(
            right: 14,
            top: 8,
            child: Icon(
              Icons.help_outline_rounded,
              size: 22,
              color: Colors.amberAccent.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernSearchPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final bool isDark;

  _ModernSearchPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final lensRimPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    final lensGlassPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    final handlePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    final radarArcPaint = Paint()
      ..color = isDark ? Colors.white24 : Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final centerOffset = Offset(size.width * 0.44, size.height * 0.42);
    const double lensRadius = 28.0;

    // Draw lens fill & rim
    canvas.drawCircle(centerOffset, lensRadius, lensGlassPaint);
    canvas.drawCircle(centerOffset, lensRadius, lensRimPaint);

    // Inner scanning radar arcs
    final rectSmall = Rect.fromCircle(center: centerOffset, radius: 14);
    final rectMedium = Rect.fromCircle(center: centerOffset, radius: 21);
    canvas.drawArc(rectSmall, -0.6, 1.4, false, radarArcPaint);
    canvas.drawArc(rectMedium, -0.8, 1.8, false, radarArcPaint);

    // Handle
    final handleStart = Offset(
      centerOffset.dx + lensRadius * 0.72,
      centerOffset.dy + lensRadius * 0.72,
    );
    final handleEnd = Offset(size.width * 0.86, size.height * 0.86);
    canvas.drawLine(handleStart, handleEnd, handlePaint);
  }

  @override
  bool shouldRepaint(covariant _ModernSearchPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isDark != isDark;
  }
}
