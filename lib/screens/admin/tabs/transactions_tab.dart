import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/receipt.dart';
import '../../../providers/currency_provider.dart';
import '../../../providers/localization_provider.dart';

class TransactionsTab extends StatelessWidget {
  final List<Receipt> receipts;
  final bool isDark;
  final LocalizationProvider localization;
  final Function(Receipt) onViewReceiptDetail;

  const TransactionsTab({
    super.key,
    required this.receipts,
    required this.isDark,
    required this.localization,
    required this.onViewReceiptDetail,
  });

  @override
  Widget build(BuildContext context) {
    if (receipts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              localization.translate('no_purchases'),
              style: GoogleFonts.outfit(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: receipts.length,
      itemBuilder: (context, index) {
        final r = receipts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
          ),
          elevation: 0,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: Colors.teal.shade500.withValues(alpha: 0.1),
              child: const Icon(Icons.receipt, color: Colors.teal),
            ),
            title: Text(
              r.id,
              style: GoogleFonts.shareTechMono(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${r.date.day}.${r.date.month}.${r.date.year} - ${r.date.hour}:${r.date.minute.toString().padLeft(2, '0')} • ${r.items.length} ${localization.translate('item')}\n${r.paymentMethod}',
              style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  CurrencyProvider.formatFromContext(context, r.totalAmount),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: Colors.teal.shade600,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
            onTap: () => onViewReceiptDetail(r),
          ),
        );
      },
    );
  }
}
