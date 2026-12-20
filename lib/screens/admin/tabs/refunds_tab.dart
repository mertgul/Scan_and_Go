import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../providers/localization_provider.dart';
import '../../../services/server_checkout_service.dart';
import 'refunds/widgets/refund_request_card.dart';

class RefundsTab extends StatefulWidget {
  final bool isDark;
  final LocalizationProvider localization;

  const RefundsTab({
    super.key,
    required this.isDark,
    required this.localization,
  });

  @override
  State<RefundsTab> createState() => _RefundsTabState();
}

class _RefundsTabState extends State<RefundsTab> {
  final _firestore = FirebaseFirestore.instance;

  Future<void> _handleApprove(BuildContext context, String requestId, String userId, DocumentSnapshot requestDoc) async {
    final noteController = TextEditingController();
    String adminNotes = '';
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(widget.localization.isTurkish ? 'Talebi Onayla' : 'Approve Request', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.localization.isTurkish
                    ? 'İade onaylandığında tutar kullanıcının cüzdanına eklenecektir.'
                    : 'Upon approval, the refund amount will be added to the customer\'s wallet.'),
                const SizedBox(height: 16),
                TextField(
                  controller: noteController,
                  decoration: InputDecoration(
                    labelText: widget.localization.isTurkish ? 'Yönetici Notu' : 'Admin Note',
                    hintText: widget.localization.isTurkish ? 'İsteğe bağlı...' : 'Optional...',
                  ),
                  style: GoogleFonts.outfit(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.localization.translate('cancel'))),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(widget.localization.isTurkish ? 'Onayla' : 'Approve', style: GoogleFonts.outfit(color: Colors.green, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm != true) return;
      adminNotes = noteController.text.trim();
    } finally {
      noteController.dispose();
    }

    // Show loader
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator(color: Colors.teal)),
      );
    }

    try {
      final res = await ServerCheckoutService.adminProcessRefund(
        requestId: requestId,
        action: 'approve',
        adminNotes: adminNotes,
      );
      final refunded = (res['refundAmount'] as num?)?.toDouble() ?? 0.0;

      if (context.mounted) {
        Navigator.pop(context); // Close loader
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.localization.isTurkish
                ? 'Talep onaylandı ve ${refunded.toStringAsFixed(2)} TL iade edildi.'
                : 'Request approved and ${refunded.toStringAsFixed(2)} TL refunded.'),
            backgroundColor: Colors.green.shade700,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loader
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _handleReject(BuildContext context, String requestId) async {
    final noteController = TextEditingController();
    String adminNotes = '';
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(widget.localization.isTurkish ? 'Talebi Reddet' : 'Reject Request', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.localization.isTurkish
                    ? 'Bu iade talebini reddetmek istediğinize emin misiniz?'
                    : 'Are you sure you want to reject this refund request?'),
                const SizedBox(height: 16),
                TextField(
                  controller: noteController,
                  decoration: InputDecoration(
                    labelText: widget.localization.isTurkish ? 'Red Nedeni / Yönetici Notu' : 'Rejection Reason / Admin Note',
                    hintText: widget.localization.isTurkish ? 'Zorunlu...' : 'Required...',
                  ),
                  style: GoogleFonts.outfit(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.localization.translate('cancel'))),
            TextButton(
              onPressed: () {
                if (noteController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(widget.localization.isTurkish ? 'Lütfen bir açıklama yazın.' : 'Please provide a note.')),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(widget.localization.isTurkish ? 'Reddet' : 'Reject', style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm != true) return;
      adminNotes = noteController.text.trim();
    } finally {
      noteController.dispose();
    }

    try {
      await ServerCheckoutService.adminProcessRefund(
        requestId: requestId,
        action: 'reject',
        adminNotes: adminNotes,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.localization.isTurkish ? 'Talep reddedildi.' : 'Request rejected.'), backgroundColor: Colors.redAccent),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestore.collection('refund_requests').orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Colors.teal));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                widget.localization.isTurkish
                    ? 'İade talepleri yüklenemedi: ${snapshot.error}'
                    : 'Failed to load refund requests: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.w600),
              ),
            ),
          );
        }
        final requests = snapshot.data?.docs ?? [];
        if (requests.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assignment_return_outlined, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  widget.localization.isTurkish ? 'Hiç iade talebi bulunmuyor.' : 'No refund requests found.',
                  style: GoogleFonts.outfit(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final doc = requests[index];
            return RefundRequestCard(
              doc: doc,
              isDark: widget.isDark,
              localization: widget.localization,
              onApprove: (reqId, uid, requestDoc) => _handleApprove(context, reqId, uid, requestDoc),
              onReject: (reqId) => _handleReject(context, reqId),
            );
          },
        );
      },
    );
  }
}
