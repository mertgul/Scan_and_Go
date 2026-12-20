import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../models/receipt.dart';
import '../../../providers/localization_provider.dart';

class RecentTransactionsCard extends StatelessWidget {
  final List<Receipt> receipts;
  final bool isDark;
  final bool isTurkish;
  final Function(Receipt) onViewReceiptDetail;
  final VoidCallback onViewAllTransactions;

  const RecentTransactionsCard({
    super.key,
    required this.receipts,
    required this.isDark,
    required this.isTurkish,
    required this.onViewReceiptDetail,
    required this.onViewAllTransactions,
  });

  @override
  Widget build(BuildContext context) {
    final loc = Provider.of<LocalizationProvider>(context, listen: false);
    final recent = receipts.take(5).toList();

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                loc.translate('recent_transactions'),
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              if (receipts.isNotEmpty)
                TextButton(
                  onPressed: onViewAllTransactions,
                  child: Text(
                    loc.translate('view_all'),
                    style: GoogleFonts.outfit(color: Colors.teal.shade600, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  loc.translate('no_transactions_yet'),
                  style: GoogleFonts.outfit(color: Colors.grey),
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recent.length,
              itemBuilder: (context, index) {
                final r = recent[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Colors.teal.shade50,
                    child: const Icon(Icons.receipt, color: Colors.teal),
                  ),
                  title: Text(
                    r.id,
                    style: GoogleFonts.shareTechMono(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${r.date.day}.${r.date.month} - ${r.date.hour}:${r.date.minute.toString().padLeft(2, '0')} • ${r.paymentMethod}',
                    style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                  ),
                  trailing: Text(
                    '${r.totalAmount.toStringAsFixed(2)} TL',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.teal.shade600, fontSize: 14),
                  ),
                  onTap: () => onViewReceiptDetail(r),
                );
              },
            ),
        ],
      ),
    );
  }
}
