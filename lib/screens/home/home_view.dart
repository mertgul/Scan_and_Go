import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/product.dart';
import '../../models/store.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/database_service.dart';
import '../../widgets/common/skeletons/product_card_skeleton.dart';
import 'models/home_category.dart';
import 'widgets/category_grid_section.dart';
import 'widgets/hero_promo_carousel.dart';
import 'widgets/home_header.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/money_loyalty_banner.dart';
import 'widgets/product_card.dart';
import 'widgets/search_results.dart';

class HomeView extends StatefulWidget {
  final VoidCallback onOpenScanner;
  final ValueChanged<HomeCategory?>? onOpenCategories;

  const HomeView({
    super.key,
    required this.onOpenScanner,
    this.onOpenCategories,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAllDealsSheet(
    BuildContext context,
    List<Product> deals,
    LocalizationProvider localization,
    ThemeProvider themeProvider,
  ) {
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (_, scrollController) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTr ? 'Kaçırılmayacak fırsatlar' : 'Unmissable deals',
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                      Text(
                        isTr
                            ? 'Sepetine ekle, avantajı yakala.'
                            : 'Add to cart and catch the savings.',
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: AppColors.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            Expanded(
              child: deals.isEmpty
                  ? Center(
                      child: Text(
                        isTr ? 'Aktif fırsat ürünü bulunamadı.' : 'No active deals found.',
                        style: GoogleFonts.outfit(color: AppColors.textSecondary(isDark)),
                      ),
                    )
                  : GridView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: deals.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.68,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemBuilder: (_, index) => GridProductCard(
                        product: deals[index],
                        localization: localization,
                        themeProvider: themeProvider,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMoneyAdvantagesSheet(
    BuildContext context,
    LocalizationProvider localization,
    ThemeProvider themeProvider,
    int loyaltyPoints,
  ) {
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;
    final coupons = DatabaseService.coupons;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: HomeMarketPalette.moneyPurple,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'money',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTr ? 'Money Avantajların' : 'Your Money Rewards',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(isDark),
                        ),
                      ),
                      Text(
                        isTr
                            ? 'Mevcut Puanın: $loyaltyPoints Puan'
                            : 'Available Points: $loyaltyPoints Pts',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: HomeMarketPalette.moneyPurple,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              isTr ? 'Aktif İndirim Kuponları' : 'Active Discount Coupons',
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: 10),
            ...coupons.map(
              (coupon) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? HomeMarketPalette.moneyBannerBgDark
                      : HomeMarketPalette.moneyBannerBgLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      color: HomeMarketPalette.moneyPurple,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            coupon.code,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: isDark
                                  ? Colors.white
                                  : HomeMarketPalette.moneyTextLight,
                            ),
                          ),
                          Text(
                            isTr
                                ? 'Sepette %${(coupon.discountPercent * 100).round()} indirim sağlar'
                                : 'Gives ${(coupon.discountPercent * 100).round()}% off at checkout',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : HomeMarketPalette.moneySubtextLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: HomeMarketPalette.moneyPurple,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '%${(coupon.discountPercent * 100).round()}',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final cart = Provider.of<CartProvider>(context, listen: false);
    context.select<CartProvider, Store?>((c) => c.activeStore);
    context.select<CartProvider, bool>((c) => c.isCatalogMode);

    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);

    // İki kart yan yana sığacak ve sonraki kartın kenarı görünecek ideal genişlik
    final dealCardWidth = ((screenWidth - 44) / 2).clamp(152.0, 195.0);
    final dealListHeight = 248.0 * (textScale > 1.15 ? textScale * 0.92 : 1.0);

    final allProducts = DatabaseService.products;
    final storeProducts = allProducts
        .where((p) => cart.isProductInStore(p))
        .map((p) => cart.getStoreProduct(p))
        .toList();
    final effectiveCatalog = storeProducts.isNotEmpty ? storeProducts : allProducts;

    final discountedFiltered = DatabaseService.getDiscountedProducts()
        .where((p) => cart.isProductInStore(p))
        .map((p) => cart.getStoreProduct(p))
        .toList();
    final dealProducts = discountedFiltered.isNotEmpty
        ? discountedFiltered
        : (DatabaseService.getDiscountedProducts().isNotEmpty
            ? DatabaseService.getDiscountedProducts()
            : effectiveCatalog.take(6).toList());

    final popularProducts = effectiveCatalog.take(6).toList();

    return Container(
      color: isDark ? AppColors.surfaceDark : Colors.white,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: HomeHeader(
                localization: localization,
                themeProvider: themeProvider,
              ),
            ),
            SliverToBoxAdapter(
              child: HomeSearchBar(
                controller: _searchController,
                searchQuery: _searchQuery,
                localization: localization,
                isDark: isDark,
                onChanged: (val) => setState(() => _searchQuery = val),
                onClear: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                onOpenScanner: widget.onOpenScanner,
              ),
            ),
            if (_searchQuery.isNotEmpty)
              SearchResults(
                searchQuery: _searchQuery,
                localization: localization,
                onCategorySelected: (cat) {
                  _searchController.text = cat;
                  setState(() => _searchQuery = cat);
                },
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: HeroPromoCarousel(
                    localization: localization,
                    isDark: isDark,
                    onExploreFresh: () => widget.onOpenCategories?.call(homeCategories.first),
                    onOpenScanner: widget.onOpenScanner,
                    onShowDeals: () =>
                        _showAllDealsSheet(context, dealProducts, localization, themeProvider),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: CategoryGridSection(
                  localization: localization,
                  isDark: isDark,
                  onSeeAll: () => widget.onOpenCategories?.call(null),
                  onCategoryTap: (cat) => widget.onOpenCategories?.call(cat),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: isDark ? AppColors.borderDark : const Color(0xFFF1F2F4),
                  ),
                ),
              ),
              // Kaçırılmayacak fırsatlar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTr ? 'Kaçırılmayacak fırsatlar' : 'Unmissable deals',
                              style: GoogleFonts.outfit(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary(isDark),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isTr
                                  ? 'Sepetine ekle, avantajı yakala.'
                                  : 'Add to cart and catch the savings.',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: AppColors.textSecondary(isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _showAllDealsSheet(context, dealProducts, localization, themeProvider),
                        style: TextButton.styleFrom(
                          foregroundColor: HomeMarketPalette.brandOrange,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          isTr ? 'Tümünü gör' : 'See all',
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: dealListHeight,
                  child: dealProducts.isEmpty
                      ? ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: 3,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (_, _) => const ProductCardSkeleton.horizontal(),
                        )
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: dealProducts.length,
                          itemBuilder: (context, index) {
                            return HorizontalProductCard(
                              product: dealProducts[index],
                              localization: localization,
                              themeProvider: themeProvider,
                              cardWidth: dealCardWidth,
                            );
                          },
                        ),
                ),
              ),
              // Money ile daha avantajlı bannerı
              SliverToBoxAdapter(
                child: MoneyLoyaltyBanner(
                  localization: localization,
                  isDark: isDark,
                  loyaltyPoints: auth.loyaltyPoints,
                  onTap: () => _showMoneyAdvantagesSheet(
                    context,
                    localization,
                    themeProvider,
                    auth.loyaltyPoints,
                  ),
                ),
              ),
              // Popüler ürünler (kaydırınca keşif için)
              if (popularProducts.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          localization.translate('popular_products'),
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(isDark),
                          ),
                        ),
                        TextButton(
                          onPressed: () => widget.onOpenCategories?.call(null),
                          style: TextButton.styleFrom(
                            foregroundColor: HomeMarketPalette.brandOrange,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            isTr ? 'Tümünü gör' : 'See all',
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.68,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        return GridProductCard(
                          product: popularProducts[index],
                          localization: localization,
                          themeProvider: themeProvider,
                        );
                      },
                      childCount: popularProducts.length,
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ],
        ),
      ),
    );
  }
}
