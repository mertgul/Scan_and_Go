import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../models/receipt.dart';
import '../../../../providers/localization_provider.dart';
import '../../../../providers/theme_provider.dart';
import 'receipt_card_edge_painter.dart';

class DigitalReceiptCard extends StatelessWidget {
  final Receipt receipt;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const DigitalReceiptCard({
    super.key,
    required this.receipt,
    required this.localization,
    required this.themeProvider,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CustomPaint(
          painter: ReceiptCardEdgePainter(
            color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.white,
            borderColor: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Market Header
                Center(
                  child: Column(
                    children: [
                      Text(
                        'SCAN & GO MARKET',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        '${receipt.date.day}.${receipt.date.month}.${receipt.date.year} - ${receipt.date.hour}:${receipt.date.minute.toString().padLeft(2, '0')}',
                        style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 32),

                // Purchased Item Rows
                Text(
                  localization.translate('items').toUpperCase(),
                  style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                ...receipt.items.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${item.quantity}x ${localization.isTurkish ? item.product.turkishName : item.product.name}',
                            style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${item.totalEffectivePrice.toStringAsFixed(2)} TL',
                          style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 32),

                // Calculation summary
                _buildSummaryRow(localization.translate('subtotal'), '${receipt.subtotal.toStringAsFixed(2)} TL'),
                if (receipt.savings > 0) ...[
                  const SizedBox(height: 8),
                  _buildSummaryRow(
                    localization.translate('discount'),
                    '-${receipt.savings.toStringAsFixed(2)} TL',
                    color: Colors.green.shade600,
                    bold: true,
                  ),
                ],
                const SizedBox(height: 8),
                _buildSummaryRow(localization.translate('tax'), '${receipt.tax.toStringAsFixed(2)} TL'),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      localization.translate('total'),
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      '${receipt.totalAmount.toStringAsFixed(2)} TL',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.teal.shade600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? color, bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: color,
            fontWeight: bold ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
