import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/market_screen_palettes.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/image_precache_helper.dart';
import 'login/widgets/login_form_fields.dart';
import 'login/widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _obscureText = true;
  bool _isLoggingIn = false;
  bool _isSignUp = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoggingIn = true;
      _errorMessage = null;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final localization = Provider.of<LocalizationProvider>(context, listen: false);

    bool success = _isSignUp
        ? await authProvider.signUp(
            _emailController.text,
            _passwordController.text,
            _nameController.text,
          )
        : await authProvider.login(
            _emailController.text,
            _passwordController.text,
          );

    if (mounted) {
      setState(() {
        _isLoggingIn = false;
        if (!success) {
          _errorMessage = authProvider.lastAuthError ??
              (_isSignUp
                  ? (localization.isTurkish
                      ? 'Kayıt olunamadı. Lütfen tekrar deneyin.'
                      : 'Sign up failed. Please try again.')
                  : (localization.isTurkish
                      ? 'Geçersiz e-posta veya şifre.'
                      : 'Invalid email or password.'));
        }
      });
    }
  }

  void _handleGoogleSignIn() async {
    setState(() {
      _isLoggingIn = true;
      _errorMessage = null;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.loginWithGoogle();

    if (mounted) {
      setState(() {
        _isLoggingIn = false;
        if (!success) {
          _errorMessage =
              Provider.of<LocalizationProvider>(context, listen: false).isTurkish
                  ? 'Google ile giriş iptal edildi veya başarısız oldu.'
                  : 'Google sign-in was cancelled or failed.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ImagePrecacheHelper.precacheProductImages(context);
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;
    final palette = MarketScreenPalettes.auth;

    return Scaffold(
      backgroundColor: MarketScreenPalettes.pageBg(isDark),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Üst marka & dil/tema çubuğu
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: palette.softBg(isDark),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Hero(
                                tag: 'app_logo',
                                child: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 22,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                localization.translate('app_title'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () => localization.toggleLanguage(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: MarketScreenPalettes.cardBg(isDark),
                                border: Border.all(
                                  color: MarketScreenPalettes.cardBorder(isDark),
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isTr ? 'TR' : 'EN',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                              color: isDark
                                  ? Colors.amber
                                  : AppColors.textSecondary(isDark),
                            ),
                            onPressed: () => themeProvider.toggleTheme(),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Pastel hero karşılama kartı (Ana sayfa slider diliyle uyumlu)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: isDark
                            ? [const Color(0xFF132A28), const Color(0xFF1B3A37)]
                            : [const Color(0xFFE6FAF6), const Color(0xFFD5F5EE)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isTr ? 'AKILLI MARKET DENEYİMİ' : 'SMART MARKET EXPERIENCE',
                                style: GoogleFonts.outfit(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: palette.chipText(isDark),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isSignUp
                                    ? (isTr ? 'Kayıt Olun' : 'Create Account')
                                    : localization.translate('login_title'),
                                style: GoogleFonts.outfit(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary(isDark),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isTr
                                    ? 'Barkodu tara, sepete ekle ve sırada beklemeden çık.'
                                    : 'Scan barcodes, add to cart and skip the checkout line.',
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.shopping_basket_outlined,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Temiz beyaz/koyu form kartı
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: MarketScreenPalettes.cardBg(isDark),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: MarketScreenPalettes.cardBorder(isDark),
                      ),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.error.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    color: AppColors.error,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: GoogleFonts.outfit(
                                        color: AppColors.error,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          LoginFormFields(
                            isSignUp: _isSignUp,
                            obscureText: _obscureText,
                            nameController: _nameController,
                            emailController: _emailController,
                            passwordController: _passwordController,
                            localization: localization,
                            isDark: isDark,
                            onToggleObscure: () =>
                                setState(() => _obscureText = !_obscureText),
                            onSubmit: _handleLogin,
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _isLoggingIn ? null : _handleLogin,
                            child: _isLoggingIn
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _isSignUp
                                        ? (isTr ? 'Kayıt Ol' : 'Sign Up')
                                        : localization.translate('login_button'),
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15.5,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          GoogleSignInButton(
                            localization: localization,
                            isDark: isDark,
                            isLoggingIn: _isLoggingIn,
                            onPressed: _handleGoogleSignIn,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => setState(() {
                              _isSignUp = !_isSignUp;
                              _errorMessage = null;
                            }),
                            child: Text(
                              _isSignUp
                                  ? (isTr
                                      ? 'Zaten hesabınız var mı? Giriş Yapın'
                                      : 'Already have an account? Login')
                                  : (isTr
                                      ? 'Hesabınız yok mu? Kayıt Olun'
                                      : 'Don\'t have an account? Sign Up'),
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w600,
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
