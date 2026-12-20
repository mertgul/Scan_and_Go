import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../../store_map_screen.dart';

class ProductDetailLocationCard extends StatelessWidget {
  final Product product;
  final LocalizationProvider localization;
  final bool isDark;
  final Color primaryColor;

  const ProductDetailLocationCard({
    super.key,
    required this.product,
    required this.localization,
    required this.isDark,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final hasCoordinates = product.aisleX != null && product.aisleY != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_on_outlined, color: primaryColor, size: 20),
              const SizedBox(width: 8),
              Text(
                localization.isTurkish ? 'Reyon Konumu' : 'Aisle Location',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isDark ? Colors.white : Colors.blueGrey.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasCoordinates
                ? (localization.isTurkish
                    ? 'Bu ürün ${product.turkishCategory.split('(').last.replaceAll(')', '')} konumunda yer almaktadır.'
                    : 'This product is located at ${product.category}.')
                : (localization.isTurkish
                    ? 'Reyon konumu atanmamış.'
                    : 'Aisle location not assigned.'),
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          if (hasCoordinates) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  elevation: 0,
                ),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: Text(
                  localization.isTurkish ? 'Haritada Rota Çiz' : 'Draw Route on Map',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: () {
                  Navigator.pop(context); // close dialog
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => StoreMapScreen(targetProduct: product),
                    ),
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
