import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Her ekranın kendi kimliğine özel vurgu rengi ve pastel yüzeyleri
/// ile ana sayfadaki temiz market kart dilini paylaşan renk sistemi.
class ScreenAccentPalette {
  final Color accent;
  final Color softBgLight;
  final Color softBgDark;
  final Color chipTextLight;
  final Color chipTextDark;

  const ScreenAccentPalette({
    required this.accent,
    required this.softBgLight,
    required this.softBgDark,
    required this.chipTextLight,
    required this.chipTextDark,
  });

  Color softBg(bool isDark) => isDark ? softBgDark : softBgLight;
  Color chipText(bool isDark) => isDark ? chipTextDark : chipTextLight;
}

abstract class MarketScreenPalettes {
  // Ortak temiz market yüzeyi & kenarlıklar
  static Color pageBg(bool isDark) =>
      isDark ? AppColors.surfaceDark : const Color(0xFFFAFAFB);
  static Color cardBg(bool isDark) =>
      isDark ? AppColors.cardDark : Colors.white;
  static Color cardBorder(bool isDark) =>
      isDark ? AppColors.borderDark : const Color(0xFFECEEF2);
  static Color softInputBg(bool isDark) =>
      isDark ? const Color(0xFF151E34) : const Color(0xFFF4F5F7);

  /// Sepetim: Zümrüt Yeşili & Nane Pastel
  static const ScreenAccentPalette cart = ScreenAccentPalette(
    accent: Color(0xFF059669),
    softBgLight: Color(0xFFECFDF5),
    softBgDark: Color(0xFF112922),
    chipTextLight: Color(0xFF047857),
    chipTextDark: Color(0xFF6EE7B7),
  );

  /// Favorilerim: Gül Mercan & Soft Pembe
  static const ScreenAccentPalette favorites = ScreenAccentPalette(
    accent: Color(0xFFE11D48),
    softBgLight: Color(0xFFFFF1F2),
    softBgDark: Color(0xFF2D161E),
    chipTextLight: Color(0xFFBE123C),
    chipTextDark: Color(0xFFFDA4AF),
  );

  /// Hesabım / Profil: İndigo & Lavanta Pastel
  static const ScreenAccentPalette profile = ScreenAccentPalette(
    accent: Color(0xFF4F46E5),
    softBgLight: Color(0xFFEEF2FF),
    softBgDark: Color(0xFF1E1E3A),
    chipTextLight: Color(0xFF4338CA),
    chipTextDark: Color(0xFFA5B4FC),
  );

  /// Ödeme: Kobalt / Safir Mavi & Buz Mavisi
  static const ScreenAccentPalette payment = ScreenAccentPalette(
    accent: Color(0xFF2563EB),
    softBgLight: Color(0xFFEFF6FF),
    softBgDark: Color(0xFF17233B),
    chipTextLight: Color(0xFF1D4ED8),
    chipTextDark: Color(0xFF93C5FD),
  );

  /// Geçmiş & Dijital Fiş: Menekşe Moru & Leylak
  static const ScreenAccentPalette receipt = ScreenAccentPalette(
    accent: Color(0xFF7C3AED),
    softBgLight: Color(0xFFF5F3FF),
    softBgDark: Color(0xFF241B38),
    chipTextLight: Color(0xFF6D28D9),
    chipTextDark: Color(0xFFC4B5FD),
  );

  /// Şube Seçimi: Okyanus / Gök Mavisi
  static const ScreenAccentPalette store = ScreenAccentPalette(
    accent: Color(0xFF0284C7),
    softBgLight: Color(0xFFF0F9FF),
    softBgDark: Color(0xFF152736),
    chipTextLight: Color(0xFF0369A1),
    chipTextDark: Color(0xFF7DD3FC),
  );

  /// Giriş / Kayıt: Derin Mercan-Teal Kombinasyonu
  static const ScreenAccentPalette auth = ScreenAccentPalette(
    accent: Color(0xFF0D9488),
    softBgLight: Color(0xFFF0FDFA),
    softBgDark: Color(0xFF132A28),
    chipTextLight: Color(0xFF0F766E),
    chipTextDark: Color(0xFF5EEAD4),
  );
}
