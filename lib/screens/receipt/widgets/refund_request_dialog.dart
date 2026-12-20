import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/receipt.dart';
import '../../../models/cart_item.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import 'refund_request_inputs.dart';

class RefundRequestDialog extends StatefulWidget {
  final Receipt receipt;
  final AuthProvider auth;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final List<DocumentSnapshot> existingRequests;

  const RefundRequestDialog({
    super.key,
    required this.receipt,
    required this.auth,
    required this.localization,
    required this.themeProvider,
    required this.existingRequests,
  });

  @override
  State<RefundRequestDialog> createState() => _RefundRequestDialogState();
}

class _RefundRequestDialogState extends State<RefundRequestDialog> {
  CartItem? _selectedItem;
  int _selectedQuantity = 1;
  String _selectedReason = 'reason_wrong_price';
  final _detailsController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  int _getRemainingQuantity(CartItem item) {
    int purchasedQty = item.quantity;
    int requestedQty = 0;

    for (var doc in widget.existingRequests) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && data['productId'] == item.product.id && data['status'] != 'rejected') {
        requestedQty += (data['quantity'] as num).toInt();
      }
    }

    int remaining = purchasedQty - requestedQty;
    return remaining < 0 ? 0 : remaining;
  }

  Future<void> _submitRequest() async {
    if (_selectedItem == null) return;
    setState(() => _isSubmitting = true);

    final firestore = FirebaseFirestore.instance;
    final requestId = firestore.collection('refund_requests').doc().id;
    final productPrice = _selectedItem!.product.effectivePrice;
    final refundAmount = productPrice * _selectedQuantity;

    final requestData = {
      'id': requestId,
      'userId': widget.auth.email != null && widget.auth.isMockAuthenticated 
          ? 'mock_${widget.auth.email!.replaceAll('@', '_').replaceAll('.', '_')}'
          : (widget.receipt.userId ?? widget.auth.username),
      'userName': widget.auth.username,
      'userEmail': widget.auth.email,
      'receiptId': widget.receipt.id,
      'productId': _selectedItem!.product.id,
      'productNameEN': _selectedItem!.product.name,
      'productNameTR': _selectedItem!.product.turkishName,
      'productPrice': productPrice,
      'quantity': _selectedQuantity,
      'refundAmount': refundAmount,
      'reason': widget.localization.translate(_selectedReason),
      'reasonKey': _selectedReason,
      'reasonDetails': _detailsController.text.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'adminNotes': '',
    };

    try {
      await firestore.collection('refund_requests').doc(requestId).set(requestData);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.localization.translate('refund_request_success'), style: GoogleFonts.outfit()),
            backgroundColor: Colors.teal.shade700,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e', style: GoogleFonts.outfit()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeProvider.isDarkMode;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final refundList = widget.receipt.items.where((item) => _getRemainingQuantity(item) > 0).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.localization.translate('dispute_refund_title'),
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 16),
              if (refundList.isEmpty) ...[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24.0),
                    child: Text(
                      widget.localization.isTurkish 
                          ? 'Bu fişteki tüm ürünler için iade talebi oluşturulmuş.'
                          : 'All items in this receipt have already been requested for refund.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(color: Colors.grey, fontSize: 14),
                    ),
                  ),
                ),
              ] else ...[
                RefundRequestInputs(
                  refundList: refundList,
                  selectedItem: _selectedItem,
                  selectedQuantity: _selectedQuantity,
                  selectedReason: _selectedReason,
                  detailsController: _detailsController,
                  localization: widget.localization,
                  isDark: isDark,
                  cardColor: cardColor,
                  onItemChanged: (item) => setState(() {
                    _selectedItem = item;
                    _selectedQuantity = 1;
                  }),
                  onQuantityChanged: (val) => setState(() {
                    if (val != null) _selectedQuantity = val;
                  }),
                  onReasonChanged: (val) => setState(() {
                    if (val != null) _selectedReason = val;
                  }),
                  getRemainingQuantity: _getRemainingQuantity,
                ),
                if (_selectedItem != null) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade500.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.teal.shade500.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.localization.isTurkish ? 'İade Edilecek Tutar:' : 'Refund Amount:',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, color: Colors.teal.shade700),
                        ),
                        Text(
                          '${(_selectedItem!.product.effectivePrice * _selectedQuantity).toStringAsFixed(2)} TL',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.teal.shade700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade600,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _isSubmitting ? null : _submitRequest,
                      child: _isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                              widget.localization.translate('submit_request'),
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
