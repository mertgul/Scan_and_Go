import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/market_screen_palettes.dart';
import '../../../providers/localization_provider.dart';
import 'forgot_password_dialog.dart';

class LoginFormFields extends StatelessWidget {
  final bool isSignUp;
  final bool obscureText;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final LocalizationProvider localization;
  final bool isDark;
  final Color accentColor;
  final bool showForgotPassword;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  const LoginFormFields({
    super.key,
    required this.isSignUp,
    required this.obscureText,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.localization,
    required this.isDark,
    this.accentColor = const Color(0xFF4D8A24),
    this.showForgotPassword = true,
    required this.onToggleObscure,
    required this.onSubmit,
  });

  InputDecoration _pillDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    final fillColor = isDark
        ? MarketScreenPalettes.softInputBg(true)
        : const Color(0xFFF3F4F0);
    final hintColor = isDark
        ? AppColors.textSecondaryDark
        : const Color(0xFF8C9289);

    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.outfit(
        fontSize: 14,
        color: hintColor,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 18, right: 10),
        child: Icon(icon, size: 20, color: hintColor),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 24),
      suffixIcon: suffixIcon != null
          ? Padding(
              padding: const EdgeInsets.only(right: 8),
              child: suffixIcon,
            )
          : null,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(
          color: isDark ? AppColors.borderDark : Colors.transparent,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: accentColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: AppColors.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: isSignUp
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextFormField(
                    controller: nameController,
                    keyboardType: TextInputType.name,
                    textInputAction: TextInputAction.next,
                    style: GoogleFonts.outfit(color: AppColors.textPrimary(isDark)),
                    decoration: _pillDecoration(
                      hint: localization.isTurkish ? 'Ad Soyad' : 'Full Name',
                      icon: Icons.person_outline_rounded,
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? localization.translate('required_field')
                        : null,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: GoogleFonts.outfit(color: AppColors.textPrimary(isDark)),
          decoration: _pillDecoration(
            hint: localization.isTurkish ? 'E-posta' : 'Email Address',
            icon: Icons.mail_outline_rounded,
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return localization.translate('required_field');
            }
            if (!val.contains('@')) {
              return localization.isTurkish
                  ? 'Geçerli bir e-posta girin'
                  : 'Enter a valid email';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: passwordController,
          obscureText: obscureText,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => onSubmit(),
          style: GoogleFonts.outfit(color: AppColors.textPrimary(isDark)),
          decoration: _pillDecoration(
            hint: localization.translate('password'),
            icon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              icon: Icon(
                obscureText
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: isDark ? AppColors.textSecondaryDark : const Color(0xFF8C9289),
              ),
              onPressed: onToggleObscure,
            ),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) {
              return localization.translate('required_field');
            }
            if (val.length < 6) {
              return localization.isTurkish
                  ? 'En az 6 karakter olmalıdır'
                  : 'Must be at least 6 characters';
            }
            return null;
          },
        ),
        if (!isSignUp && showForgotPassword)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => ForgotPasswordDialog.show(context),
              child: Text(
                localization.isTurkish ? 'Şifremi Unuttum' : 'Forgot Password?',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
