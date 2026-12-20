import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/product.dart';
import '../../models/store.dart';
import '../../providers/cart_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/database_service.dart';
import '../../widgets/app_cached_image.dart';
import '../checklist/shopping_checklist_screen.dart';
import 'models/home_category.dart';
import 'widgets/grid_product_card.dart';

class CategoriesScreen extends StatefulWidget {
  final HomeCategory? initialCategory;
  final VoidCallback onOpenScanner;

  const CategoriesScreen({
    super.key,
    this.initialCategory,
    required this.onOpenScanner,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String? _selectedCategoryId;
  String _filterQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategory?.id;
  }

  @override
  void didUpdateWidget(covariant CategoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory?.id != oldWidget.initialCategory?.id &&
        widget.initialCategory != null) {
      _selectedCategoryId = widget.initialCategory!.id;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context, listen: false);
    context.select<CartProvider, Store?>((c) => c.activeStore);
    context.select<CartProvider, bool>((c) => c.isCatalogMode);

    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    final allStoreProducts = DatabaseService.products
        .where((p) => cart.isProductInStore(p))
        .map((p) => cart.getStoreProduct(p))
        .toList();
    final sourceProducts =
        allStoreProducts.isNotEmpty ? allStoreProducts : DatabaseService.products;

    HomeCategory? selectedCat;
    if (_selectedCategoryId != null) {
      for (final c in homeCategories) {
        if (c.id == _selectedCategoryId) {
          selectedCat = c;
          break;
        }
      }
    }

    List<Product> filteredProducts = sourceProducts;
    if (selectedCat != null) {
      filteredProducts =
          filteredProducts.where((p) => selectedCat!.matchesProduct(p)).toList();
    }
    if (_filterQuery.trim().isNotEmpty) {
      final q = _filterQuery.trim().toLowerCase();
      filteredProducts = filteredProducts.where((p) {
        final name = (isTr ? p.turkishName : p.name).toLowerCase();
        final catName = (isTr ? p.turkishCategory : p.category).toLowerCase();
        return name.contains(q) || catName.contains(q) || p.barcode.contains(q);
      }).toList();
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.surfaceDark : const Color(0xFFFAFAFB),
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          isTr ? 'Kategoriler' : 'Categories',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(isDark),
          ),
        ),
        actions: [
          IconButton(
            tooltip: isTr ? 'Alışveriş Listem' : 'Shopping List',
            icon: Icon(
              Icons.checklist_rtl_rounded,
              color: AppColors.textPrimary(isDark),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShoppingChecklistScreen()),
              );
            },
          ),
          IconButton(
            tooltip: isTr ? 'Barkod Tara' : 'Scan Barcode',
            icon: const Icon(
              Icons.qr_code_scanner_rounded,
              color: HomeMarketPalette.brandOrange,
            ),
            onPressed: widget.onOpenScanner,
          ),
        ],
      ),
      body: Column(
        children: [
          // Arama kutusu + Kategori chipleri
          Container(
            color: isDark ? AppColors.surfaceDark : Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark
                        ? HomeMarketPalette.searchFillDark
                        : HomeMarketPalette.searchFillLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _filterQuery = v),
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      color: AppColors.textPrimary(isDark),
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.textMuted(isDark),
                      ),
                      suffixIcon: _filterQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _filterQuery = '');
                              },
                            )
                          : null,
                      hintText: isTr
                          ? 'Kategorilerde ürün ara...'
                          : 'Search inside categories...',
                      hintStyle: GoogleFonts.outfit(
                        fontSize: 13,
                        color: AppColors.textMuted(isDark),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CategoryFilterChip(
                        label: isTr ? 'Tümü' : 'All',
                        isSelected: _selectedCategoryId == null,
                        isDark: isDark,
                        onTap: () => setState(() => _selectedCategoryId = null),
                      ),
                      ...homeCategories.map(
                        (cat) => _CategoryFilterChip(
                          label: cat.title(isTr),
                          isSelected: _selectedCategoryId == cat.id,
                          isDark: isDark,
                          onTap: () => setState(() {
                            _selectedCategoryId =
                                _selectedCategoryId == cat.id ? null : cat.id;
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredProducts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: selectedCat != null
                                  ? (isDark
                                      ? selectedCat.darkPastelColor
                                      : selectedCat.pastelColor)
                                  : HomeMarketPalette.brandOrangeSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              selectedCat?.fallbackIcon ?? Icons.inventory_2_outlined,
                              size: 40,
                              color: selectedCat?.iconColor ??
                                  HomeMarketPalette.brandOrange,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isTr
                                ? 'Bu kategoride henüz ürün bulunmuyor'
                                : 'No products in this category yet',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isTr
                                ? 'Diğer kategorilere göz atabilir veya barkod tarayabilirsiniz.'
                                : 'Browse other categories or scan a barcode.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              color: AppColors.textSecondary(isDark),
                            ),
                          ),
                          if (_selectedCategoryId != null || _filterQuery.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _selectedCategoryId = null;
                                  _filterQuery = '';
                                });
                              },
                              child: Text(
                                isTr ? 'Tüm Ürünleri Göster' : 'Show All Products',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w700,
                                  color: HomeMarketPalette.brandOrange,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : CustomScrollView(
                    slivers: [
                      if (_selectedCategoryId == null && _filterQuery.isEmpty)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 108,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              scrollDirection: Axis.horizontal,
                              itemCount: homeCategories.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final cat = homeCategories[index];
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedCategoryId = cat.id),
                                  child: SizedBox(
                                    width: 72,
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? cat.darkPastelColor
                                                : cat.pastelColor,
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          padding: const EdgeInsets.all(6),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: AppCachedImage(
                                              imageUrl: cat.imageUrl,
                                              fit: BoxFit.cover,
                                              fallbackIcon: cat.fallbackIcon,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          cat.title(isTr),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.outfit(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: AppColors.textPrimary(isDark),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.68,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => GridProductCard(
                              product: filteredProducts[index],
                              localization: localization,
                              themeProvider: themeProvider,
                            ),
                            childCount: filteredProducts.length,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _CategoryFilterChip({
    required this.label,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? HomeMarketPalette.brandOrange
                : (isDark ? AppColors.cardDark : const Color(0xFFF3F4F6)),
            borderRadius: BorderRadius.circular(20),
            border: isSelected
                ? null
                : Border.all(
                    color: isDark ? AppColors.borderDark : const Color(0xFFE5E7EB),
                  ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? Colors.white
                  : AppColors.textPrimary(isDark),
            ),
          ),
        ),
      ),
    );
  }
}
