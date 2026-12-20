import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/config/app_environment.dart';
import '../../../../widgets/app_cached_image.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';

import '../../../services/weighing_barcode_parser.dart';

class MockScannerHelper extends StatelessWidget {
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final Function(String) onScanProduct;

  const MockScannerHelper({
    super.key,
    required this.localization,
    required this.themeProvider,
    required this.onScanProduct,
  });

  @override
  Widget build(BuildContext context) {
    if (!AppEnvironment.showQuickTestChips) {
      return const SizedBox.shrink();
    }

    final cart = Provider.of<CartProvider>(context, listen: false);

    final sampleWeighingBarcodes = [
      {
        'label': localization.isTurkish ? '🍎 Elma 750g (Terazi)' : '🍎 Apple 750g (Scale)',
        'barcode': WeighingBarcodeParser.generateWeighingBarcode(pluCode: '00001', weightGrams: 750),
      },
      {
        'label': localization.isTurkish ? '🍅 Domates 1.2kg (Terazi)' : '🍅 Tomato 1.2kg (Scale)',
        'barcode': WeighingBarcodeParser.generateWeighingBarcode(pluCode: '00002', weightGrams: 1200),
      },
      {
        'label': localization.isTurkish ? '🥒 Salatalık 550g (Terazi)' : '🥒 Cucumber 550g (Scale)',
        'barcode': WeighingBarcodeParser.generateWeighingBarcode(pluCode: '00003', weightGrams: 550),
      },
      {
        'label': localization.isTurkish ? '🍌 Muz 800g (Terazi)' : '🍌 Banana 800g (Scale)',
        'barcode': WeighingBarcodeParser.generateWeighingBarcode(pluCode: '00004', weightGrams: 800),
      },
      {
        'label': localization.isTurkish ? '🏷️ Fiyat Gömülü (45.50 TL)' : '🏷️ Price Embedded (45.50 TL)',
        'barcode': WeighingBarcodeParser.generateWeighingBarcode(prefix: '29', pluCode: '00001', weightGrams: 4550),
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localization.translate('quick_scan_helper'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DatabaseService.products
              .where((p) => cart.isProductInStore(p))
              .map((product) {
            return ActionChip(
              avatar: AppCachedImage(
                imageUrl: product.imageUrl,
                width: 24,
                height: 24,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: themeProvider.isDarkMode
                  ? Colors.grey.shade800
                  : Colors.teal.shade50.withValues(alpha: 0.6),
              side: BorderSide(
                color: themeProvider.isDarkMode
                    ? Colors.grey.shade700
                    : Colors.teal.shade100,
              ),
              label: Text(
                localization.isTurkish ? product.turkishName : product.name,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: themeProvider.isDarkMode ? Colors.white : Colors.teal.shade800,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onPressed: () => onScanProduct(product.barcode),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(Icons.scale, size: 18, color: Colors.amber),
            const SizedBox(width: 6),
            Text(
              localization.isTurkish ? 'GS1 / EAN-13 Terazi Barkodları (Tartılı Ürünler)' : 'GS1 / EAN-13 Weighing Barcodes',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.amber.shade700),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: sampleWeighingBarcodes.map((item) {
            return ActionChip(
              avatar: const Icon(Icons.scale_outlined, size: 16, color: Colors.amber),
              backgroundColor: themeProvider.isDarkMode
                  ? Colors.amber.shade900.withValues(alpha: 0.3)
                  : Colors.amber.shade50,
              side: BorderSide(
                color: themeProvider.isDarkMode ? Colors.amber.shade700 : Colors.amber.shade300,
              ),
              label: Text(
                item['label']!,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: themeProvider.isDarkMode ? Colors.amber.shade200 : Colors.amber.shade900,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => onScanProduct(item['barcode']!),
            );
          }).toList(),
        ),
      ],
    );
  }
}
