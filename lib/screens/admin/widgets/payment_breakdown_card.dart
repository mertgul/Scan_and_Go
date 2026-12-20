import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PaymentBreakdownCard extends StatelessWidget {
  final double totalSales;
  final Map<String, double> paymentBreakdown;
  final bool isDark;
  final bool isTurkish;

  const PaymentBreakdownCard({
    super.key,
    required this.totalSales,
    required this.paymentBreakdown,
    required this.isDark,
    required this.isTurkish,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isTurkish ? 'Ödeme Yöntemleri Dağılımı' : 'Payment Methods Distribution',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 20),
          if (totalSales == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  isTurkish ? 'Veri bulunmuyor' : 'No data available',
                  style: GoogleFonts.outfit(color: Colors.grey),
                ),
              ),
            )
          else
            ...paymentBreakdown.entries.map((entry) {
              final pct = entry.value / totalSales;
              final Color methodColor = _methodColor(entry.key);
              
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        Text(
                          '${entry.value.toStringAsFixed(2)} TL (${(pct * 100).toStringAsFixed(0)}%)',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: pct,
                        color: methodColor,
                        backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                        minHeight: 10,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  /// Ödeme yöntemi adına göre tutarlı bir renk döndürür.
  /// Kart, nakit ve mobil ödeme yöntemleri ayrı renklerle gösterilir.
  static Color _methodColor(String method) {
    final normalized = method.toLowerCase();
    if (normalized.contains('kart') ||
        normalized.contains('card') ||
        normalized.contains('kredi') ||
        normalized.contains('credit')) {
      return Colors.teal;
    }
    if (normalized.contains('nakit') ||
        normalized.contains('cash') ||
        normalized.contains('bar') ||
        normalized.contains('efectivo')) {
      return Colors.orange;
    }
    if (normalized.contains('mobil') ||
        normalized.contains('mobile') ||
        normalized.contains('apple') ||
        normalized.contains('google') ||
        normalized.contains('puan')) {
      return Colors.purple;
    }
    return Colors.blueGrey;
  }
}
