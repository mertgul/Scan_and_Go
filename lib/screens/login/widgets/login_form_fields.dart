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
    required this.onToggleObscure,
    required this.onSubmit,
  });

  InputDecoration _marketDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    final accent = MarketScreenPalettes.auth.accent;
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.outfit(
        fontSize: 13.5,
        color: AppColors.textSecondary(isDark),
      ),
      prefixIcon: Icon(icon, size: 20, color: accent),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: MarketScreenPalettes.softInputBg(isDark),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: MarketScreenPalettes.cardBorder(isDark)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: MarketScreenPalettes.cardBorder(isDark)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isSignUp) ...[
          TextFormField(
            controller: nameController,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            style: GoogleFonts.outfit(color: AppColors.textPrimary(isDark)),
            decoration: _marketDecoration(
              label: localization.isTurkish ? 'Ad Soyad' : 'Full Name',
              icon: Icons.person_outline_rounded,
            ),
            validator: (val) => val == null || val.trim().isEmpty
                ? localization.translate('required_field')
                : null,
          ),
          const SizedBox(height: 14),
        ],
        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          style: GoogleFonts.outfit(color: AppColors.textPrimary(isDark)),
          decoration: _marketDecoration(
            label: localization.isTurkish ? 'E-posta' : 'Email Address',
            icon: Icons.alternate_email_rounded,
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
          decoration: _marketDecoration(
            label: localization.translate('password'),
            icon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              icon: Icon(
                obscureText
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
                color: AppColors.textSecondary(isDark),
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
        if (!isSignUp)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => ForgotPasswordDialog.show(context),
              child: Text(
                localization.isTurkish ? 'Şifremi Unuttum' : 'Forgot Password?',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: MarketScreenPalettes.auth.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
