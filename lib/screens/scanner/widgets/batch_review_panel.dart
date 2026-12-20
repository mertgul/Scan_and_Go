import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/cart_item.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';

class BatchReviewPanel extends StatelessWidget {
  final List<CartItem> batchItems;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final CartProvider cart;
  final VoidCallback onClear;
  final Function(int) onDecrement;
  final Function(int) onIncrement;
  final VoidCallback onTransfer;

  const BatchReviewPanel({
    super.key,
    required this.batchItems,
    required this.localization,
    required this.themeProvider,
    required this.cart,
    required this.onClear,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    if (batchItems.isEmpty) {
      return Container(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.qr_code_scanner, color: Colors.teal, size: 36),
            ),
            const SizedBox(height: 12),
            Text(
              isTr ? 'Çoklu Tarama Modu Aktif' : 'Batch Scanning Active',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.black87),
            ),
            const SizedBox(height: 4),
            Text(
              isTr 
                  ? 'Ürün barkodlarını arka arkaya okutun. Taranan ürünler burada listelenecektir.'
                  : 'Scan multiple barcodes in succession. Scanned products will list here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Container(
      color: isDark ? const Color(0xFF0F172A) : Colors.white,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      isTr 
                          ? 'Geçici Liste (${batchItems.fold(0, (sum, i) => sum + i.quantity)} Ürün)' 
                          : 'Pending List (${batchItems.fold(0, (sum, i) => sum + i.quantity)} Items)',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: isDark ? Colors.white : Colors.blueGrey.shade900),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: isTr ? 'Geçici listeyi temizle' : 'Clear pending batch list',
                  child: TextButton.icon(
                    icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.redAccent),
                    label: Text(isTr ? 'Temizle' : 'Clear', style: GoogleFonts.outfit(color: Colors.redAccent, fontSize: 12)),
                    onPressed: onClear,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: batchItems.length,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemBuilder: (context, index) {
                final item = batchItems[index];
                final name = isTr ? item.product.turkishName : item.product.name;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                              overflow: TextOverflow.ellipsis,
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${item.product.price.toStringAsFixed(2)} TL',
                                style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            button: true,
                            label: '$name ${isTr ? 'adet azalt' : 'decrease quantity'}',
                            child: IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 20, color: Colors.teal),
                              onPressed: () => onDecrement(index),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                            child: Text(
                              item.quantity.toString(),
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13, color: isDark ? Colors.white : Colors.black87),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: '$name ${isTr ? 'adet artır' : 'increase quantity'}',
                            child: IconButton(
                              icon: const Icon(Icons.add_circle_outline, size: 20, color: Colors.teal),
                              onPressed: () => onIncrement(index),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: Semantics(
                button: true,
                label: isTr ? 'Tüm taranan ürünleri sepete aktar' : 'Transfer all scanned products to cart',
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.shopping_cart, color: Colors.white),
                  label: Text(
                    isTr ? 'Sepete Aktar' : 'Transfer to Cart',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade600,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: onTransfer,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
