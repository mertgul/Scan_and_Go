import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../widgets/app_cached_image.dart';
import '../../../../../models/product.dart';
import '../../../../../providers/localization_provider.dart';

class ProductTabTile extends StatelessWidget {
  final Product product;
  final bool isDark;
  final LocalizationProvider localization;
  final Function(Product) onEditProduct;
  final Function(Product)? onDeleteProduct;

  const ProductTabTile({
    super.key,
    required this.product,
    required this.isDark,
    required this.localization,
    required this.onEditProduct,
    this.onDeleteProduct,
  });

  @override
  Widget build(BuildContext context) {
    final name = localization.isTurkish ? product.turkishName : product.name;
    final category = localization.isTurkish ? product.turkishCategory : product.category;
    final bool isMobile = MediaQuery.of(context).size.width < 500;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppCachedImage(
                  imageUrl: product.imageUrl,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(12),
                  fallbackIcon: Icons.image_not_supported,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${localization.translate('barcode')}: ${product.barcode}',
                        style: GoogleFonts.shareTechMono(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${localization.isTurkish ? 'Stok' : 'Stock'}: ${product.stockQuantity}',
                        style: GoogleFonts.outfit(
                          color: product.stockQuantity < 5 ? Colors.redAccent : Colors.grey,
                          fontWeight: product.stockQuantity < 5 ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade500.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          category,
                          style: GoogleFonts.outfit(
                            color: Colors.teal.shade600,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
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
                      Text(
                        '${product.price.toStringAsFixed(2)} TL',
                        style: GoogleFonts.outfit(
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey,
                          fontSize: 11,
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
                if (!isMobile) ...[
                  const SizedBox(width: 10),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blueGrey, size: 20),
                        onPressed: () => onEditProduct(product),
                      ),
                      if (onDeleteProduct != null)
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          onPressed: () => onDeleteProduct!(product),
                        ),
                    ],
                  ),
                ],
              ],
            ),
            if (isMobile) ...[
              const Divider(height: 12, thickness: 0.5),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.edit, size: 16, color: Colors.blueGrey),
                    label: Text(
                      localization.isTurkish ? 'Düzenle' : 'Edit',
                      style: GoogleFonts.outfit(color: Colors.blueGrey, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => onEditProduct(product),
                  ),
                  if (onDeleteProduct != null) ...[
                    const SizedBox(width: 12),
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                      label: Text(
                        localization.isTurkish ? 'Sil' : 'Delete',
                        style: GoogleFonts.outfit(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () => onDeleteProduct!(product),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
