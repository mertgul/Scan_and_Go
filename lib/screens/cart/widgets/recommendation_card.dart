import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../models/product.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';

class RecommendationCard extends StatelessWidget {
  final Product product;
  final String reason;
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const RecommendationCard({
    super.key,
    required this.product,
    required this.reason,
    required this.cart,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = themeProvider.isDarkMode;

    return Container(
      width: 280,
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        children: [
          // Product image left side
          AppCachedImage(
            imageUrl: product.imageUrl,
            width: 90,
            height: double.infinity,
            fit: BoxFit.cover,
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
          ),
          // Product details right side
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localization.isTurkish ? product.turkishName : product.name,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: isDark ? Colors.white : Colors.blueGrey.shade900,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reason,
                        style: GoogleFonts.outfit(
                          fontSize: 10,
                          color: Colors.teal.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.hasDiscount) ...[
                            Text(
                              '${product.price.toStringAsFixed(2)} TL',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                color: Colors.grey,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            Text(
                              '${product.discountPrice!.toStringAsFixed(2)} TL',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: Colors.green.shade600,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ] else
                            Text(
                              '${product.price.toStringAsFixed(2)} TL',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: isDark ? Colors.white : Colors.blueGrey.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal.shade600,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(36, 36),
                          elevation: 0,
                        ),
                        onPressed: () {
                          final added = cart.addItem(product);
                          if (added) {
                            ScaffoldMessenger.of(context).clearSnackBars();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: Colors.teal.shade700,
                                content: Row(
                                  children: [
                                    const Icon(Icons.check_circle, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${localization.isTurkish ? product.turkishName : product.name} ${localization.translate('scan_success')}',
                                        style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        child: const Icon(Icons.add, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
