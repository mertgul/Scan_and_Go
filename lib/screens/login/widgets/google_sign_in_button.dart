import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../providers/localization_provider.dart';

class GoogleSignInButton extends StatelessWidget {
  final LocalizationProvider localization;
  final bool isDark;
  final bool isLoggingIn;
  final VoidCallback? onPressed;

  const GoogleSignInButton({
    super.key,
    required this.localization,
    required this.isDark,
    required this.isLoggingIn,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: isDark ? const Color(0xFF334155) : Colors.white,
        foregroundColor: isDark ? Colors.white : Colors.grey.shade800,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isDark ? Colors.transparent : Colors.grey.shade300),
        ),
      ),
      icon: AppCachedImage(
        imageUrl: 'https://www.gstatic.com/images/branding/product/2x/googleg_32dp.png',
        height: 20,
        width: 20,
        fit: BoxFit.contain,
        fallbackIcon: Icons.g_mobiledata,
      ),
      label: Text(
        localization.isTurkish ? 'Google ile Giriş Yap' : 'Sign in with Google',
        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
      ),
      onPressed: isLoggingIn ? null : onPressed,
    );
  }
}
