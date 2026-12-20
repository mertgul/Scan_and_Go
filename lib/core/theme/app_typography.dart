import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Central Design System Typography Tokens for Scan & Go.
///
/// Headings utilize Google Fonts [Outfit] for modern, bold geometric character.
/// Body text, captions, and labels utilize Google Fonts [Plus Jakarta Sans] for high legibility.
abstract class AppTypography {
  // --- Font Family Getters ---
  static TextStyle outfit({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return TextStyle(
        fontFamily: 'Outfit',
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    return GoogleFonts.outfit(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle plusJakartaSans({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  // --- Semantic Heading Styles (Outfit) ---
  static TextStyle h1(bool isDark) => outfit(
        fontSize: 30,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary(isDark),
        letterSpacing: -0.5,
      );

  static TextStyle h2(bool isDark) => outfit(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary(isDark),
        letterSpacing: -0.3,
      );

  static TextStyle h3(bool isDark) => outfit(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary(isDark),
      );

  static TextStyle titleLarge(bool isDark) => outfit(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary(isDark),
      );

  static TextStyle titleMedium(bool isDark) => outfit(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary(isDark),
      );

  // --- Semantic Body & Content Styles (Plus Jakarta Sans) ---
  static TextStyle bodyLarge(bool isDark) => plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: AppColors.textPrimary(isDark),
      );

  static TextStyle bodyMedium(bool isDark) => plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: AppColors.textPrimary(isDark),
      );

  static TextStyle bodySecondary(bool isDark) => plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: AppColors.textSecondary(isDark),
      );

  static TextStyle bodySmall(bool isDark) => plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.normal,
        color: AppColors.textSecondary(isDark),
      );

  static TextStyle caption(bool isDark) => plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.textMuted(isDark),
      );

  static TextStyle labelBold(bool isDark) => plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary(isDark),
      );

  static TextStyle buttonText({Color color = Colors.white}) => outfit(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: color,
        letterSpacing: 0.2,
      );

  // --- Full Material 3 TextTheme Generator ---
  static TextTheme buildTextTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = AppColors.textPrimary(isDark);
    final secondary = AppColors.textSecondary(isDark);

    return TextTheme(
      displayLarge: outfit(fontSize: 48, fontWeight: FontWeight.bold, color: primary),
      displayMedium: outfit(fontSize: 36, fontWeight: FontWeight.bold, color: primary),
      displaySmall: outfit(fontSize: 30, fontWeight: FontWeight.bold, color: primary),
      headlineLarge: outfit(fontSize: 28, fontWeight: FontWeight.bold, color: primary),
      headlineMedium: outfit(fontSize: 24, fontWeight: FontWeight.bold, color: primary),
      headlineSmall: outfit(fontSize: 20, fontWeight: FontWeight.w600, color: primary),
      titleLarge: outfit(fontSize: 18, fontWeight: FontWeight.w600, color: primary),
      titleMedium: outfit(fontSize: 16, fontWeight: FontWeight.w600, color: primary),
      titleSmall: outfit(fontSize: 14, fontWeight: FontWeight.w600, color: primary),
      bodyLarge: plusJakartaSans(fontSize: 16, fontWeight: FontWeight.normal, color: primary),
      bodyMedium: plusJakartaSans(fontSize: 14, fontWeight: FontWeight.normal, color: primary),
      bodySmall: plusJakartaSans(fontSize: 12, fontWeight: FontWeight.normal, color: secondary),
      labelLarge: plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600, color: primary),
      labelMedium: plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w500, color: secondary),
      labelSmall: plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w500, color: secondary),
    );
  }
}
