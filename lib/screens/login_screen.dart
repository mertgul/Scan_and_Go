import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/image_precache_helper.dart';
import 'login/widgets/forgot_password_dialog.dart';
import 'login/widgets/google_sign_in_button.dart';
import 'login/widgets/login_form_fields.dart';
import 'login/widgets/market_hero_illustration.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  static const Color _marketGreenDark = Color(0xFF2B561A);
  static const Color _marketGreenMid = Color(0xFF539026);
  static const Color _marketGreenBright = Color(0xFF7BB935);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _obscureText = true;
  bool _keepSignedIn = true;
  bool _isLoggingIn = false;
  bool _isSignUp = false;
  bool _isCtaPressed = false;
  String? _errorMessage;

  late final AnimationController _entranceController;
  late final AnimationController _idleController;

  late final Animation<Offset> _cartSlideAnimation;
  late final Animation<double> _cartRollProgress;
  late final Animation<double> _headerFadeAnimation;
  late final Animation<Offset> _headerSlideAnimation;
  late final Animation<double> _brandFadeAnimation;
  late final Animation<Offset> _brandSlideAnimation;
  late final Animation<double> _formFadeAnimation;
  late final Animation<Offset> _formSlideAnimation;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );

    _idleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _cartSlideAnimation = Tween<Offset>(
      begin: const Offset(-1.15, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.62, curve: Curves.easeOutCubic),
      ),
    );

    _cartRollProgress = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.62, curve: Curves.easeOutCubic),
    );

    _headerFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.08, 0.55, curve: Curves.easeOut),
    );

    _headerSlideAnimation = Tween<Offset>(
      begin: const Offset(0.0, -0.18),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.08, 0.58, curve: Curves.easeOutCubic),
      ),
    );

    _brandFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.28, 0.82, curve: Curves.easeOut),
    );

    _brandSlideAnimation = Tween<Offset>(
      begin: const Offset(-0.14, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.28, 0.82, curve: Curves.easeOutCubic),
      ),
    );

    _formFadeAnimation = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.35, 1.0, curve: Curves.easeOut),
    );

    _formSlideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _idleController.dispose();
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

    final bool success = _isSignUp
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

  void _toggleAuthMode() {
    setState(() {
      _isSignUp = !_isSignUp;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    ImagePrecacheHelper.precacheProductImages(context);
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    final pageBg = isDark ? AppColors.surfaceDark : Colors.white;
    final accentGreen = isDark ? const Color(0xFF4ADE80) : _marketGreenMid;

    return Scaffold(
      backgroundColor: pageBg,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ÜST YUVARLATILMIŞ MARKET HERO ALANI
                  _buildAnimatedHeroHeader(
                    context: context,
                    isDark: isDark,
                    isTr: isTr,
                    localization: localization,
                    themeProvider: themeProvider,
                  ),

                  // ALT FORM ALANI (Yumuşak yukarı kayma + fade)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: FadeTransition(
                        opacity: _formFadeAnimation,
                        child: SlideTransition(
                          position: _formSlideAnimation,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 280),
                                    switchInCurve: Curves.easeOutCubic,
                                    transitionBuilder: (child, anim) => FadeTransition(
                                      opacity: anim,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, 0.16),
                                          end: Offset.zero,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    ),
                                    child: Align(
                                      key: ValueKey(_isSignUp),
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        _isSignUp
                                            ? (isTr ? 'Hesap Oluştur' : 'Create Account')
                                            : localization.translate('login_title'),
                                        style: GoogleFonts.outfit(
                                          fontSize: 27,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.4,
                                          color: AppColors.textPrimary(isDark),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  if (_errorMessage != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.error.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(18),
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
                                    accentColor: accentGreen,
                                    showForgotPassword: false,
                                    onToggleObscure: () =>
                                        setState(() => _obscureText = !_obscureText),
                                    onSubmit: _handleLogin,
                                  ),

                                  // "Oturumu açık tut" & "Şifremi Unuttum?" satırı
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => setState(
                                            () => _keepSignedIn = !_keepSignedIn,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 6),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                AnimatedContainer(
                                                  duration: const Duration(milliseconds: 180),
                                                  width: 18,
                                                  height: 18,
                                                  decoration: BoxDecoration(
                                                    color: _keepSignedIn
                                                        ? _marketGreenBright
                                                        : Colors.transparent,
                                                    borderRadius: BorderRadius.circular(5),
                                                    border: Border.all(
                                                      color: _keepSignedIn
                                                          ? _marketGreenBright
                                                          : AppColors.textSecondary(isDark),
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: _keepSignedIn
                                                      ? const Icon(
                                                          Icons.check_rounded,
                                                          size: 13,
                                                          color: Colors.white,
                                                        )
                                                      : null,
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Text(
                                                    isTr
                                                        ? 'Oturumu açık tut'
                                                        : 'Keep me signed in',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 12.5,
                                                      color: AppColors.textSecondary(isDark),
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (!_isSignUp) ...[
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: TextButton(
                                            style: TextButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            ),
                                            onPressed: () => ForgotPasswordDialog.show(context),
                                            child: Text(
                                              isTr ? 'Şifremi Unuttum?' : 'Forgot Password?',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.outfit(
                                                fontSize: 12.5,
                                                color: accentGreen,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),

                                  const SizedBox(height: 16),

                                  // Tam yuvarlak gradyan giriş / kayıt butonu
                                  GestureDetector(
                                    onTapDown: (_) => setState(() => _isCtaPressed = true),
                                    onTapUp: (_) => setState(() => _isCtaPressed = false),
                                    onTapCancel: () => setState(() => _isCtaPressed = false),
                                    child: AnimatedScale(
                                      scale: _isCtaPressed ? 0.98 : 1.0,
                                      duration: const Duration(milliseconds: 110),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(30),
                                          gradient: const LinearGradient(
                                            colors: [_marketGreenDark, _marketGreenBright],
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: _marketGreenMid.withValues(alpha: 0.28),
                                              blurRadius: 14,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(30),
                                            onTap: _isLoggingIn ? null : _handleLogin,
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 16),
                                              child: Center(
                                                child: _isLoggingIn
                                                    ? const SizedBox(
                                                        height: 20,
                                                        width: 20,
                                                        child: CircularProgressIndicator(
                                                          color: Colors.white,
                                                          strokeWidth: 2,
                                                        ),
                                                      )
                                                    : AnimatedSwitcher(
                                                        duration: const Duration(milliseconds: 220),
                                                        child: Text(
                                                          key: ValueKey(_isSignUp),
                                                          _isSignUp
                                                              ? (isTr ? 'Kayıt Ol' : 'Sign Up')
                                                              : localization.translate('login_button'),
                                                          style: GoogleFonts.outfit(
                                                            color: Colors.white,
                                                            fontWeight: FontWeight.w700,
                                                            fontSize: 15.5,
                                                          ),
                                                        ),
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 18),

                                  // Ayırıcı çizgi
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Divider(
                                          color: isDark
                                              ? AppColors.borderDark
                                              : const Color(0xFFE5E7EB),
                                        ),
                                      ),
                                      Flexible(
                                        flex: 3,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          child: Text(
                                            isTr
                                                ? 'Veya şununla devam et'
                                                : 'Or continue with',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.outfit(
                                              fontSize: 12,
                                              color: AppColors.textSecondary(isDark),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(
                                          color: isDark
                                              ? AppColors.borderDark
                                              : const Color(0xFFE5E7EB),
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 16),

                                  GoogleSignInButton(
                                    localization: localization,
                                    isDark: isDark,
                                    isLoggingIn: _isLoggingIn,
                                    onPressed: _handleGoogleSignIn,
                                  ),

                                  const SizedBox(height: 18),

                                  Center(
                                    child: TextButton(
                                      onPressed: _toggleAuthMode,
                                      child: Text.rich(
                                        TextSpan(
                                          style: GoogleFonts.outfit(
                                            fontSize: 13.5,
                                            color: AppColors.textSecondary(isDark),
                                          ),
                                          children: [
                                            TextSpan(
                                              text: _isSignUp
                                                  ? (isTr
                                                      ? 'Zaten hesabınız var mı? '
                                                      : 'Already have an account? ')
                                                  : (isTr
                                                      ? 'Hesabınız yok mu? '
                                                      : 'Don\'t have an account? '),
                                            ),
                                            TextSpan(
                                              text: _isSignUp
                                                  ? (isTr ? 'Giriş Yapın' : 'Log In')
                                                  : (isTr ? 'Kayıt Olun' : 'Sign Up'),
                                              style: TextStyle(
                                                color: accentGreen,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnimatedHeroHeader({
    required BuildContext context,
    required bool isDark,
    required bool isTr,
    required LocalizationProvider localization,
    required ThemeProvider themeProvider,
  }) {
    final gradientColors = isDark
        ? [const Color(0xFF142E12), const Color(0xFF28551D), const Color(0xFF3E7B26)]
        : [_marketGreenDark, _marketGreenMid, _marketGreenBright];

    return FadeTransition(
      opacity: _headerFadeAnimation,
      child: SlideTransition(
        position: _headerSlideAnimation,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _marketGreenDark.withValues(alpha: isDark ? 0.35 : 0.18),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 10, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Üst kompakt dil & tema kontrolleri
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () => localization.toggleLanguage(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.24),
                                ),
                              ),
                              child: Text(
                                isTr ? 'TR' : 'EN',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: Colors.white,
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
                              color: isDark ? Colors.amber.shade300 : Colors.white,
                              size: 20,
                            ),
                            onPressed: () => themeProvider.toggleTheme(),
                          ),
                        ],
                      ),

                      // Marka sloganı (sol) + Soldan kayarak giren Market Arabası illüstrasyonu (sağ)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: FadeTransition(
                              opacity: _brandFadeAnimation,
                              child: SlideTransition(
                                position: _brandSlideAnimation,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Hero(
                                      tag: 'app_logo',
                                      child: Material(
                                        color: Colors.transparent,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text.rich(
                                            TextSpan(
                                              style: GoogleFonts.outfit(
                                                fontSize: 30,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.7,
                                                color: Colors.white,
                                              ),
                                              children: const [
                                                TextSpan(text: 'Scan'),
                                                TextSpan(
                                                  text: '&Go.',
                                                  style: TextStyle(color: Color(0xFFD9F99D)),
                                                ),
                                              ],
                                            ),
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 260),
                                      child: Text(
                                        key: ValueKey('tagline_${isTr}_$_isSignUp'),
                                        _isSignUp
                                            ? (isTr
                                                ? 'Sepetini tara,\nsaniyeler içinde çık.'
                                                : 'Scan your basket,\ncheck out in seconds.')
                                            : (isTr
                                                ? 'Taze ürünler,\nkasada bekleme yok.'
                                                : 'Fresh groceries,\nzero checkout lines.'),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          fontSize: 13.5,
                                          height: 1.35,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white.withValues(alpha: 0.90),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: SlideTransition(
                                position: _cartSlideAnimation,
                                child: MarketHeroIllustration(
                                  rollProgress: _cartRollProgress,
                                  idleProgress: _idleController,
                                  isSignUp: _isSignUp,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
