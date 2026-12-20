import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/localization_provider.dart';

class PromoCouponBanner extends StatelessWidget {
  final LocalizationProvider localization;

  const PromoCouponBanner({
    super.key,
    required this.localization,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.shade50.withValues(alpha: 0.8),
        border: Border.all(color: Colors.amber.shade200, width: 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_offer, color: Colors.amber),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localization.isTurkish
                      ? 'SAVE10 Kodu ile %10 İndirim!'
                      : '10% Off with SAVE10 Code!',
                  style: GoogleFonts.outfit(
                    color: Colors.amber.shade900,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  localization.isTurkish
                      ? 'Sepet ekranında kuponu uygulayabilirsiniz.'
                      : 'Apply coupon code during checkout screen.',
                  style: GoogleFonts.outfit(
                    color: Colors.amber.shade900,
                    fontSize: 12,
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
