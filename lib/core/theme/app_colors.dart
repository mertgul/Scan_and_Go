import 'package:flutter/material.dart';

/// Central Design System Color Tokens for Scan & Go.
///
/// Curated harmonious palette with Emerald Teal, Electric Sky Blue,
/// Amber Gold, Obsidian Navy dark mode, and soft Slate light mode.
abstract class AppColors {
  // --- Primary Palette ---
  /// Deep Emerald Teal for Light Theme
  static const Color primaryLight = Color(0xFF0F766E);

  /// Vibrant Neon Mint for Dark Theme
  static const Color primaryDark = Color(0xFF2DD4BF);

  // --- Secondary Palette ---
  /// Electric Sky Blue for Light Theme
  static const Color secondaryLight = Color(0xFF0EA5E9);

  /// Cyan Glow for Dark Theme
  static const Color secondaryDark = Color(0xFF38BDF8);

  // --- Accent & Semantic States ---
  /// Amber Gold Accent / Warning
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);

  /// Emerald Green Success
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFFD1FAE5);

  /// Crimson Coral Error
  static const Color error = Color(0xFFEF4444);
  static const Color errorLight = Color(0xFFFEE2E2);

  /// Royal Purple Info
  static const Color info = Color(0xFF8B5CF6);
  static const Color infoLight = Color(0xFFEDE9FE);

  // --- Surface & Backgrounds ---
  /// Slate 50 Soft Background
  static const Color surfaceLight = Color(0xFFF8FAFC);

  /// Pure White Card Surface
  static const Color cardLight = Color(0xFFFFFFFF);

  /// Obsidian Navy Deep Background for Dark Theme
  static const Color surfaceDark = Color(0xFF0B132B);

  /// Deep Slate Card Surface for Dark Theme
  static const Color cardDark = Color(0xFF1C2541);

  // --- Borders & Dividers ---
  /// Slate 200 Border for Light Theme
  static const Color borderLight = Color(0xFFE2E8F0);

  /// Slate 700 Border for Dark Theme
  static const Color borderDark = Color(0xFF334155);

  // --- Typography Colors ---
  /// Slate 900 Primary Text in Light Theme
  static const Color textPrimaryLight = Color(0xFF0F172A);

  /// Slate 500 Secondary Text in Light Theme
  static const Color textSecondaryLight = Color(0xFF64748B);

  /// Slate 400 Muted Text in Light Theme
  static const Color textMutedLight = Color(0xFF94A3B8);

  /// Slate 50 Primary Text in Dark Theme
  static const Color textPrimaryDark = Color(0xFFF8FAFC);

  /// Slate 400 Secondary Text in Dark Theme
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  /// Slate 500 Muted Text in Dark Theme
  static const Color textMutedDark = Color(0xFF64748B);

  // --- Shimmer & Placeholder Tokens ---
  static const Color shimmerBaseLight = Color(0xFFE2E8F0);
  static const Color shimmerHighlightLight = Color(0xFFF1F5F9);
  static const Color shimmerBaseDark = Color(0xFF1C2541);
  static const Color shimmerHighlightDark = Color(0xFF334155);

  // --- Dynamic Theme Selectors ---
  static Color primary(bool isDark) => isDark ? primaryDark : primaryLight;
  static Color secondary(bool isDark) => isDark ? secondaryDark : secondaryLight;
  static Color surface(bool isDark) => isDark ? surfaceDark : surfaceLight;
  static Color card(bool isDark) => isDark ? cardDark : cardLight;
  static Color border(bool isDark) => isDark ? borderDark : borderLight;
  static Color textPrimary(bool isDark) => isDark ? textPrimaryDark : textPrimaryLight;
  static Color textSecondary(bool isDark) => isDark ? textSecondaryDark : textSecondaryLight;
  static Color textMuted(bool isDark) => isDark ? textMutedDark : textMutedLight;
  static Color shimmerBase(bool isDark) => isDark ? shimmerBaseDark : shimmerBaseLight;
  static Color shimmerHighlight(bool isDark) => isDark ? shimmerHighlightDark : shimmerHighlightLight;
}
