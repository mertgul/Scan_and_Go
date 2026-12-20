import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/receipt.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/currency_provider.dart';
import 'refund_request_dialog.dart';

class RefundDisputeSection extends StatelessWidget {
  final Receipt receipt;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final AuthProvider auth;

  const RefundDisputeSection({
    super.key,
    required this.receipt,
    required this.localization,
    required this.themeProvider,
    required this.auth,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('refund_requests')
          .where('receiptId', isEqualTo: receipt.id)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.teal));
        }

        final requests = snapshot.data?.docs ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Text(
                localization.translate('dispute_refund_title'),
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.blueGrey.shade800,
                ),
              ),
            ),
            if (requests.isNotEmpty) ...[
              Card(
                color: cardColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: requests.length,
                  separatorBuilder: (ctx, idx) => const Divider(height: 24),
                  itemBuilder: (ctx, idx) {
                    final req = requests[idx].data();
                    final status = req['status'] ?? 'pending';
                    final prodName = localization.isTurkish
                        ? (req['productNameTR'] ?? req['productNameEN'] ?? '')
                        : (req['productNameEN'] ?? req['productNameTR'] ?? '');
                    final qty = req['quantity'] ?? 1;
                    final price = req['productPrice'] ?? 0.0;
                    final amount = req['refundAmount'] ?? (qty * price);
                    final reason = req['reason'] ?? '';
                    final adminNotes = req['adminNotes'] ?? '';

                    Color statusColor = Colors.orange;
                    String statusText = localization.translate('refund_status_pending');
                    if (status == 'approved') {
                      statusColor = Colors.green;
                      statusText = localization.translate('refund_status_approved');
                    } else if (status == 'rejected') {
                      statusColor = Colors.red;
                      statusText = localization.translate('refund_status_rejected');
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '$qty x $prodName',
                                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                statusText,
                                style: GoogleFonts.outfit(
                                  color: statusColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${localization.translate('refund_reason')}: $reason',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              CurrencyProvider.formatFromContext(context, (amount as num).toDouble()),
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        if (adminNotes.toString().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${localization.isTurkish ? 'Yönetici Notu:' : 'Admin Note:'} $adminNotes',
                              style: GoogleFonts.outfit(fontSize: 11, fontStyle: FontStyle.italic),
                            ),
                          ),
                        ]
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
            _buildTriggerButton(context, requests),
          ],
        );
      },
    );
  }

  Widget _buildTriggerButton(BuildContext context, List<DocumentSnapshot> requests) {
    int totalPurchased = receipt.items.fold(0, (acc, i) => acc + i.quantity);
    int totalRefunded = 0;
    for (var doc in requests) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && data['status'] != 'rejected') {
        totalRefunded += (data['quantity'] as num).toInt();
      }
    }

    if (totalRefunded >= totalPurchased) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.teal.shade600, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          foregroundColor: Colors.teal.shade600,
        ),
        icon: const Icon(Icons.assignment_return_outlined),
        label: Text(
          localization.translate('refund_request'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (ctx) => RefundRequestDialog(
              receipt: receipt,
              auth: auth,
              localization: localization,
              themeProvider: themeProvider,
              existingRequests: requests,
            ),
          );
        },
      ),
    );
  }
}
