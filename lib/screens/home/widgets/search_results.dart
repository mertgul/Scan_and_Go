import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';
import '../../../../widgets/common/empty_states/empty_search_view.dart';
import 'product_detail_dialog.dart';

class SearchResults extends StatelessWidget {
  final String searchQuery;
  final LocalizationProvider localization;
  final ValueChanged<String>? onCategorySelected;

  const SearchResults({
    super.key,
    required this.searchQuery,
    required this.localization,
    this.onCategorySelected,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    final results = DatabaseService.searchProducts(searchQuery, localization.isTurkish)
        .where((p) => cart.isProductInStore(p))
        .map((p) => cart.getStoreProduct(p))
        .toList();

    if (results.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptySearchView(
          searchQuery: searchQuery,
          onCategorySelected: onCategorySelected,
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final product = results[index];
            final cart = Provider.of<CartProvider>(context, listen: false);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => ProductDetailDialog(
                      product: product,
                      cart: cart,
                      localization: localization,
                      themeProvider: themeProvider,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      AppCachedImage(
                        imageUrl: product.imageUrl,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localization.isTurkish ? product.turkishName : product.name,
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              product.barcode,
                              style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (product.hasDiscount) ...[
                                  Text(
                                    '${product.discountPrice!.toStringAsFixed(2)} TL',
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.redAccent,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${product.price.toStringAsFixed(2)} TL',
                                    style: GoogleFonts.outfit(
                                      decoration: TextDecoration.lineThrough,
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                ] else
                                  Text(
                                    '${product.price.toStringAsFixed(2)} TL',
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.teal.shade50,
                          foregroundColor: Colors.teal,
                        ),
                        icon: const Icon(Icons.add_shopping_cart, size: 20),
                        onPressed: () {
                          final added = cart.addItem(product);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: added ? Colors.teal.shade700 : Colors.redAccent,
                              content: Text(
                                added
                                    ? '${localization.isTurkish ? product.turkishName : product.name} ${localization.translate('scan_success')}'
                                    : (localization.isTurkish ? 'Yetersiz stok!' : 'Insufficient stock!'),
                                style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                              ),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      )
                    ],
                  ),
                ),
              ),
            );
          },
          childCount: results.length,
        ),
      ),
    );
  }
}
