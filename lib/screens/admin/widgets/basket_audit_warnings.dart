import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/receipt.dart';
import '../../../providers/localization_provider.dart';

class BasketAuditWarnings extends StatelessWidget {
  final Receipt receipt;
  final LocalizationProvider localization;

  const BasketAuditWarnings({
    super.key,
    required this.receipt,
    required this.localization,
  });

  @override
  Widget build(BuildContext context) {
    final ageCheckCount = receipt.items.where((i) => i.product.requiresAgeCheck).fold(0, (sum, i) => sum + i.quantity);
    final securityTagCount = receipt.items.where((i) => i.product.hasSecurityTag).fold(0, (sum, i) => sum + i.quantity);
    
    if (ageCheckCount == 0 && securityTagCount == 0) return const SizedBox.shrink();
    
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.shade500.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.orange.shade500, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.security, color: Colors.orange.shade600),
                  const SizedBox(width: 8),
                  Text(
                    localization.isTurkish ? 'DİKKAT: UYARILAR VAR' : 'ATTENTION: WARNINGS PENDING',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.orange.shade700, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (ageCheckCount > 0)
                Text(
                  localization.isTurkish 
                      ? '• $ageCheckCount adet ürün için YAŞ KONTROLÜ yapılacak.'
                      : '• $ageCheckCount item(s) require AGE VERIFICATION.',
                  style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              if (securityTagCount > 0) ...[
                if (ageCheckCount > 0) const SizedBox(height: 6),
                Text(
                  localization.isTurkish 
                      ? '• $securityTagCount adet ürün için ALARM SÖKÜMÜ yapılacak.'
                      : '• $securityTagCount item(s) require ALARM REMOVAL.',
                  style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
