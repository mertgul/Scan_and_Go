import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../services/payment_gateway_config_service.dart';
import '../../../services/server_checkout_service.dart';

/// Stripe / iyzico / PayTR yönlendirmeli 3D Secure veya Checkout Form
/// tamamlandığında kullanıcıdan sunucu doğrulamasını tetikleyen modal.
class PspCheckoutSheet extends StatefulWidget {
  final PaymentPspType provider;
  final PaymentSessionInitResult session;
  final bool isTurkish;

  const PspCheckoutSheet({
    super.key,
    required this.provider,
    required this.session,
    required this.isTurkish,
  });

  static Future<bool?> show(
    BuildContext context, {
    required PaymentPspType provider,
    required PaymentSessionInitResult session,
    required bool isTurkish,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PspCheckoutSheet(
        provider: provider,
        session: session,
        isTurkish: isTurkish,
      ),
    );
  }

  @override
  State<PspCheckoutSheet> createState() => _PspCheckoutSheetState();
}

class _PspCheckoutSheetState extends State<PspCheckoutSheet> {
  bool _launchedExternal = false;
  bool _showOpenWarning = false;

  Future<void> _openCheckoutUrl() async {
    final urlStr = widget.session.checkoutUrl;
    if (urlStr == null || urlStr.isEmpty) return;
    final uri = Uri.tryParse(urlStr);
    if (uri != null && uri.scheme == 'https') {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) {
        setState(() {
          _launchedExternal = true;
          _showOpenWarning = false;
        });
      }
    }
  }

  void _handleVerifyPressed() {
    final hasUrl = widget.session.checkoutUrl != null && widget.session.checkoutUrl!.isNotEmpty;
    if (hasUrl && !_launchedExternal) {
      setState(() => _showOpenWarning = true);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: Colors.teal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${widget.provider.displayName} 3D Secure',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.isTurkish
                ? '${widget.provider.displayName} güvenli ödeme sayfasında ${widget.session.amount.toStringAsFixed(2)} TL tutarındaki 3D Secure işlemini tamamlayın, ardından aşağıdaki "Ödemeyi Doğrula" butonuna basın.'
                : 'Complete the ${widget.session.amount.toStringAsFixed(2)} TRY 3D Secure payment on ${widget.provider.displayName}, then press Verify Payment.',
            style: GoogleFonts.outfit(fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (widget.session.checkoutUrl != null && widget.session.checkoutUrl!.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(
                  _launchedExternal
                      ? (widget.isTurkish ? 'Ödeme Sayfasını Tekrar Aç' : 'Reopen Checkout Page')
                      : (widget.isTurkish ? '3D Secure Ödeme Sayfasını Aç' : 'Open 3D Secure Page'),
                ),
                onPressed: _openCheckoutUrl,
              ),
            ),
          if (_showOpenWarning) ...[
            const SizedBox(height: 10),
            Text(
              widget.isTurkish
                  ? 'Lütfen doğrulamadan önce 3D Secure ödeme sayfasını açıp işlemi tamamlayın.'
                  : 'Please open and complete the 3D Secure checkout page before verifying.',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.redAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(widget.isTurkish ? 'İptal' : 'Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal.shade600,
            foregroundColor: Colors.white,
          ),
          onPressed: _handleVerifyPressed,
          child: Text(widget.isTurkish ? 'Ödemeyi Doğrula' : 'Verify Payment'),
        ),
      ],
    );
  }
}
