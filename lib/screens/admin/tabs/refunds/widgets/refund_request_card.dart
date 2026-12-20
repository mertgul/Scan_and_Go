import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../../providers/localization_provider.dart';

class RefundRequestCard extends StatelessWidget {
  final DocumentSnapshot doc;
  final bool isDark;
  final LocalizationProvider localization;
  final Function(String requestId, String userId, DocumentSnapshot requestDoc) onApprove;
  final Function(String requestId) onReject;

  const RefundRequestCard({
    super.key,
    required this.doc,
    required this.isDark,
    required this.localization,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final status = data['status'] ?? 'pending';
    final qty = data['quantity'] ?? 1;
    final price = data['productPrice'] ?? 0.0;
    final amount = data['refundAmount'] ?? (qty * price);
    final reason = data['reason'] ?? '';
    final notes = data['reasonDetails'] ?? '';
    final adminNotes = data['adminNotes'] ?? '';
    final userName = data['userName'] ?? 'Müşteri';
    final userEmail = data['userEmail'] ?? '';
    final prodName = localization.isTurkish
        ? (data['productNameTR'] ?? data['productNameEN'] ?? '')
        : (data['productNameEN'] ?? data['productNameTR'] ?? '');
    final receiptId = data['receiptId'] ?? '';
    final userId = data['userId'] ?? '';

    Color statusColor = Colors.orange;
    String statusText = localization.translate('refund_status_pending');
    if (status == 'approved') {
      statusColor = Colors.green;
      statusText = localization.translate('refund_status_approved');
    } else if (status == 'rejected') {
      statusColor = Colors.red;
      statusText = localization.translate('refund_status_rejected');
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      if (userEmail.toString().isNotEmpty)
                        Text(
                          userEmail,
                          style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                        ),
                    ],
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
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localization.isTurkish ? 'Talep Edilen Ürün:' : 'Requested Product:',
                        style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$qty x $prodName',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      localization.isTurkish ? 'İade Tutarı:' : 'Refund Amount:',
                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${amount.toStringAsFixed(2)} TL',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.teal.shade600),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${localization.isTurkish ? 'Fiş No:' : 'Receipt ID:'} $receiptId',
              style: GoogleFonts.shareTechMono(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${localization.translate('refund_reason')}: ',
                  style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                Expanded(
                  child: Text(
                    reason,
                    style: GoogleFonts.outfit(fontSize: 13),
                  ),
                ),
              ],
            ),
            if (notes.toString().trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '${localization.translate('refund_description')}: $notes',
                style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey.shade500),
              ),
            ],
            if (adminNotes.toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${localization.isTurkish ? 'Yönetici Açıklaması:' : 'Admin Note:'} $adminNotes',
                  style: GoogleFonts.outfit(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
            ],
            if (status == 'pending') ...[
              const Divider(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(localization.isTurkish ? 'Reddet' : 'Reject'),
                    onPressed: () => onReject(doc.id),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.check, size: 16),
                    label: Text(localization.isTurkish ? 'Onayla' : 'Approve'),
                    onPressed: () => onApprove(doc.id, userId, doc),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
