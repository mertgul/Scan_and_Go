import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../core/theme/app_colors.dart';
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
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: isDark ? const Color(0xFF1C2541) : const Color(0xFFF6F7F4),
        foregroundColor: isDark ? Colors.white : const Color(0xFF1E293B),
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        side: BorderSide(
          color: isDark ? AppColors.borderDark : const Color(0xFFE7EAE3),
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
        localization.isTurkish ? 'Google ile Devam Et' : 'Continue with Google',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14.5),
      ),
      onPressed: isLoggingIn ? null : onPressed,
    );
  }
}
