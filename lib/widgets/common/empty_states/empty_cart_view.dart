import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../models/product.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';
import '../../app_cached_image.dart';

class EmptyCartView extends StatefulWidget {
  final bool isShared;
  final VoidCallback? onOpenScanner;

  const EmptyCartView({
    super.key,
    this.isShared = false,
    this.onOpenScanner,
  });

  @override
  State<EmptyCartView> createState() => _EmptyCartViewState();
}

class _EmptyCartViewState extends State<EmptyCartView> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: -6.0, end: 6.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    final isDark = themeProvider.isDarkMode;

    // Öneriler yalnızca gerçek katalogdan gelir; mock ürün gösterilmez.
    final recommendedProducts = DatabaseService.products
        .where((p) => cart.isProductInStore(p))
        .take(6)
        .toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 12),
          // Animated Vector Cart Illustration
          AnimatedBuilder(
            animation: _floatAnimation,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, _floatAnimation.value),
                child: child,
              );
            },
            child: _CartVectorIllustration(isDark: isDark),
          ),
          const SizedBox(height: 24),

          // Title & Subtitle
          Text(
            widget.isShared
                ? (localization.isTurkish ? 'Grup Sepeti Henüz Boş' : 'Group Cart is Empty')
                : localization.translate('empty_cart'),
            style: GoogleFonts.outfit(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              widget.isShared
                  ? (localization.isTurkish
                      ? 'Üyeler kameradan barkod okutarak ortak sepete ürün ekleyebilir.'
                      : 'Members can scan barcodes to add items to this group cart.')
                  : localization.translate('empty_cart_subtitle'),
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),

          // Action CTA Button: Barkod Okutmaya Başla
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? AppColors.primaryDark : AppColors.primaryLight,
                foregroundColor: Colors.white,
                elevation: 3,
                shadowColor: (isDark ? AppColors.primaryDark : AppColors.primaryLight).withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
              label: Text(
                localization.translate('start_scanning_btn'),
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.2,
                ),
              ),
              onPressed: () {
                AppHaptics.buttonTap();
                if (widget.onOpenScanner != null) {
                  widget.onOpenScanner!();
                } else {
                  // Standalone navigation fallback
                  Navigator.of(context).maybePop();
                }
              },
            ),
          ),

          if (recommendedProducts.isNotEmpty && !widget.isShared) ...[
            const SizedBox(height: 36),
            // Header for Popular Recommendations
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: isDark ? Colors.amberAccent : Colors.deepOrange,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    localization.translate('recommended_popular_products'),
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Horizontal Recommended Products Carousel
            SizedBox(
              height: 180,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: recommendedProducts.length,
                separatorBuilder: (context, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final product = recommendedProducts[index];
                  return _PopularProductCard(
                    product: product,
                    localization: localization,
                    isDark: isDark,
                    onAdd: () {
                      AppHaptics.buttonTap();
                      cart.addItem(product);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          duration: const Duration(seconds: 2),
                          backgroundColor: isDark ? AppColors.primaryDark : AppColors.primaryLight,
                          content: Text(
                            localization.isTurkish
                                ? '${product.turkishName} sepete eklendi!'
                                : '${product.name} added to cart!',
                            style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w500),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PopularProductCard extends StatelessWidget {
  final Product product;
  final LocalizationProvider localization;
  final bool isDark;
  final VoidCallback onAdd;

  const _PopularProductCard({
    required this.product,
    required this.localization,
    required this.isDark,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final title = localization.isTurkish ? product.turkishName : product.name;
    final price = product.hasDiscount ? product.discountPrice! : product.price;

    return Container(
      width: 140,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  child: AppCachedImage(
                    imageUrl: product.imageUrl,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                if (product.hasDiscount)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '%${((product.savings / product.price) * 100).toInt()}',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '₺${price.toStringAsFixed(2)}',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.primaryDark : AppColors.primaryLight,
                ),
              ),
              InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.primaryDark : AppColors.primaryLight).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: isDark ? AppColors.primaryDark : AppColors.primaryLight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartVectorIllustration extends StatelessWidget {
  final bool isDark;

  const _CartVectorIllustration({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;
    final secondary = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    return SizedBox(
      width: 170,
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft gradient halo
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  primary.withValues(alpha: isDark ? 0.25 : 0.15),
                  primary.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          // Custom Painted Vector Shopping Cart
          CustomPaint(
            size: const Size(130, 110),
            painter: _ModernCartPainter(
              primaryColor: primary,
              accentColor: secondary,
              isDark: isDark,
            ),
          ),
          // Floating Star Sparkle Top Right
          Positioned(
            right: 18,
            top: 14,
            child: Icon(
              Icons.auto_awesome,
              size: 24,
              color: Colors.amber.withValues(alpha: 0.85),
            ),
          ),
          // Floating Discount Tag
          Positioned(
            left: 12,
            top: 24,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.redAccent.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Text(
                '%',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernCartPainter extends CustomPainter {
  final Color primaryColor;
  final Color accentColor;
  final bool isDark;

  _ModernCartPainter({
    required this.primaryColor,
    required this.accentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final framePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final wirePaint = Paint()
      ..color = isDark ? Colors.white24 : Colors.grey.shade300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final wheelPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;

    final wheelInnerPaint = Paint()
      ..color = isDark ? Colors.black87 : Colors.white
      ..style = PaintingStyle.fill;

    // Cart body path (Side view of wire shopping cart)
    final cartPath = Path()
      ..moveTo(size.width * 0.12, size.height * 0.22) // Handle start
      ..lineTo(size.width * 0.24, size.height * 0.22) // Handle horizontal
      ..lineTo(size.width * 0.36, size.height * 0.62) // Rear slant down
      ..lineTo(size.width * 0.82, size.height * 0.62) // Bottom horizontal
      ..lineTo(size.width * 0.92, size.height * 0.26) // Front slant up
      ..lineTo(size.width * 0.30, size.height * 0.26); // Top rim

    canvas.drawPath(cartPath, framePaint);

    // Wire grid lines inside cart
    canvas.drawLine(
      Offset(size.width * 0.33, size.height * 0.44),
      Offset(size.width * 0.87, size.height * 0.44),
      wirePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.48, size.height * 0.26),
      Offset(size.width * 0.50, size.height * 0.62),
      wirePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.66, size.height * 0.26),
      Offset(size.width * 0.67, size.height * 0.62),
      wirePaint,
    );

    // Chassis legs down to wheels
    final chassisPaint = Paint()
      ..color = isDark ? Colors.white38 : Colors.grey.shade500
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(size.width * 0.38, size.height * 0.62),
      Offset(size.width * 0.38, size.height * 0.78),
      chassisPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.78, size.height * 0.62),
      Offset(size.width * 0.78, size.height * 0.78),
      chassisPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.38, size.height * 0.78),
      Offset(size.width * 0.78, size.height * 0.78),
      chassisPaint,
    );

    // Wheels
    const double wheelRadius = 8.0;
    final rearWheel = Offset(size.width * 0.38, size.height * 0.88);
    final frontWheel = Offset(size.width * 0.78, size.height * 0.88);

    canvas.drawCircle(rearWheel, wheelRadius, wheelPaint);
    canvas.drawCircle(rearWheel, wheelRadius * 0.4, wheelInnerPaint);

    canvas.drawCircle(frontWheel, wheelRadius, wheelPaint);
    canvas.drawCircle(frontWheel, wheelRadius * 0.4, wheelInnerPaint);
  }

  @override
  bool shouldRepaint(covariant _ModernCartPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isDark != isDark;
  }
}
