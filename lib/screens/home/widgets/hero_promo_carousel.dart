import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/localization_provider.dart';
import '../../../widgets/app_cached_image.dart';
import '../models/home_category.dart';

class _HeroSlideData {
  final String badgeTr;
  final String badgeEn;
  final String titleTr;
  final String titleEn;
  final String subtitleTr;
  final String subtitleEn;
  final String ctaTr;
  final String ctaEn;
  final String imageUrl;
  final IconData fallbackIcon;
  final Color bgStartLight;
  final Color bgEndLight;
  final Color bgStartDark;
  final Color bgEndDark;
  final Color accentColor;
  final VoidCallback onTap;

  const _HeroSlideData({
    required this.badgeTr,
    required this.badgeEn,
    required this.titleTr,
    required this.titleEn,
    required this.subtitleTr,
    required this.subtitleEn,
    required this.ctaTr,
    required this.ctaEn,
    required this.imageUrl,
    required this.fallbackIcon,
    required this.bgStartLight,
    required this.bgEndLight,
    required this.bgStartDark,
    required this.bgEndDark,
    required this.accentColor,
    required this.onTap,
  });
}

class HeroPromoCarousel extends StatefulWidget {
  final LocalizationProvider localization;
  final bool isDark;
  final VoidCallback onExploreFresh;
  final VoidCallback onOpenScanner;
  final VoidCallback onShowDeals;

  const HeroPromoCarousel({
    super.key,
    required this.localization,
    required this.isDark,
    required this.onExploreFresh,
    required this.onOpenScanner,
    required this.onShowDeals,
  });

  @override
  State<HeroPromoCarousel> createState() => _HeroPromoCarouselState();
}

class _HeroPromoCarouselState extends State<HeroPromoCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  Timer? _autoSlideTimer;

  @override
  void initState() {
    super.initState();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentPage + 1) % 3;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTr = widget.localization.isTurkish;
    final isDark = widget.isDark;

    final slides = [
      _HeroSlideData(
        badgeTr: 'TAZELİĞİN TAM ZAMANI',
        badgeEn: 'FRESH SEASON PICKS',
        titleTr: 'Taptaze ürünler,\ntaptaze fırsatlar.',
        titleEn: 'Farm fresh picks,\nfresh daily deals.',
        subtitleTr: 'Meyve & sebzede güzel fiyatlar',
        subtitleEn: 'Great prices on fruits & veggies',
        ctaTr: 'Hemen keşfet',
        ctaEn: 'Explore now',
        imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?w=500&q=80',
        fallbackIcon: Icons.shopping_bag_outlined,
        bgStartLight: HomeMarketPalette.heroCream,
        bgEndLight: HomeMarketPalette.heroCreamEnd,
        bgStartDark: const Color(0xFF2B1E16),
        bgEndDark: const Color(0xFF3A271B),
        accentColor: HomeMarketPalette.brandOrange,
        onTap: widget.onExploreFresh,
      ),
      _HeroSlideData(
        badgeTr: 'KASADA SIRA BEKLEME',
        badgeEn: 'SKIP THE CHECKOUT LINE',
        titleTr: 'Barkodu okut,\nanında ödeme yap!',
        titleEn: 'Scan barcodes,\npay in seconds!',
        subtitleTr: 'Telefonunla tara, QR ile çık',
        subtitleEn: 'Scan on the go & exit with QR',
        ctaTr: 'Taramaya başla',
        ctaEn: 'Start scanning',
        imageUrl: 'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?w=500&q=80',
        fallbackIcon: Icons.qr_code_scanner_rounded,
        bgStartLight: const Color(0xFFEFF8F6),
        bgEndLight: const Color(0xFFDDF1EC),
        bgStartDark: const Color(0xFF142A27),
        bgEndDark: const Color(0xFF1A3833),
        accentColor: const Color(0xFF0F766E),
        onTap: widget.onOpenScanner,
      ),
      _HeroSlideData(
        badgeTr: 'SEPETTE EKSTRA İNDİRİM',
        badgeEn: 'SPECIAL COUPON DEAL',
        titleTr: 'SAVE10 koduyla\n%10 anında avantaj.',
        titleEn: 'Get 10% off now\nwith SAVE10.',
        subtitleTr: 'Fırsat ürünlerinde ekstra kazanç',
        subtitleEn: 'Extra savings on sale items',
        ctaTr: 'Fırsatları gör',
        ctaEn: 'See deals',
        imageUrl: 'https://images.unsplash.com/photo-1607082348824-0a96f2a4b9da?w=500&q=80',
        fallbackIcon: Icons.local_offer_outlined,
        bgStartLight: const Color(0xFFF3EEFA),
        bgEndLight: const Color(0xFFE7DDF6),
        bgStartDark: const Color(0xFF241B35),
        bgEndDark: const Color(0xFF302247),
        accentColor: HomeMarketPalette.moneyPurple,
        onTap: widget.onShowDeals,
      ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 178,
          child: PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) {
              final slide = slides[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GestureDetector(
                  onTap: slide.onTap,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: isDark
                            ? [slide.bgStartDark, slide.bgEndDark]
                            : [slide.bgStartLight, slide.bgEndLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 12,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                isTr ? slide.badgeTr : slide.badgeEn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: isDark
                                      ? slide.accentColor.withValues(alpha: 0.95)
                                      : HomeMarketPalette.heroLabelBrown,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isTr ? slide.titleTr : slide.titleEn,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 17.5,
                                  height: 1.15,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : HomeMarketPalette.heroTitleDark,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isTr ? slide.subtitleTr : slide.subtitleEn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? Colors.grey.shade300
                                      : HomeMarketPalette.heroSubtext,
                                ),
                              ),
                              const SizedBox(height: 11),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: slide.accentColor,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isTr ? slide.ctaTr : slide.ctaEn,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 9,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              height: double.infinity,
                              color: isDark
                                  ? Colors.black.withValues(alpha: 0.2)
                                  : Colors.white.withValues(alpha: 0.45),
                              child: AppCachedImage(
                                imageUrl: slide.imageUrl,
                                fit: BoxFit.cover,
                                fallbackIcon: slide.fallbackIcon,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(slides.length, (index) {
            final isActive = index == _currentPage;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: isActive ? 20 : 6,
              height: 5,
              decoration: BoxDecoration(
                color: isActive
                    ? HomeMarketPalette.brandOrange
                    : (isDark ? Colors.grey.shade700 : const Color(0xFFD1D5DB)),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }
}
