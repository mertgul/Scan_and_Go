import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';

class PromoCodeForm extends StatefulWidget {
  final CartProvider cart;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;

  const PromoCodeForm({
    super.key,
    required this.cart,
    required this.localization,
    required this.themeProvider,
  });

  @override
  State<PromoCodeForm> createState() => _PromoCodeFormState();
}

class _PromoCodeFormState extends State<PromoCodeForm> {
  final TextEditingController _promoController = TextEditingController();
  String _promoFeedback = '';
  bool _isPromoSuccess = false;

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _applyPromo() {
    final code = _promoController.text.trim();
    if (code.isEmpty) return;

    final success = widget.cart.applyPromoCode(code);
    setState(() {
      if (success) {
        _promoFeedback = widget.localization.translate('promo_applied');
        _isPromoSuccess = true;
      } else {
        _promoFeedback = widget.localization.translate('promo_invalid');
        _isPromoSuccess = false;
      }
    });
    _promoController.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final cart = widget.cart;
    final localization = widget.localization;
    final themeProvider = widget.themeProvider;

    return Column(
      children: [
        if (cart.appliedPromoCode == null)
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: themeProvider.isDarkMode ? Colors.black : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: _promoController,
                    style: GoogleFonts.outfit(),
                    decoration: InputDecoration(
                      hintText: localization.translate('promo_hint'),
                      hintStyle: GoogleFonts.outfit(color: Colors.grey.shade500, fontSize: 13),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.blueGrey.shade800,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onPressed: _applyPromo,
                child: Text(
                  localization.translate('apply'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.teal.shade100),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.teal.shade700),
                    const SizedBox(width: 8),
                    Text(
                      '${cart.appliedPromoCode} ${localization.isTurkish ? 'Kuponu Uygulandı!' : 'Promo Code Applied!'}',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        color: Colors.teal.shade800,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  constraints: const BoxConstraints(),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.cancel, color: Colors.teal.shade800),
                  onPressed: () {
                    cart.removePromoCode();
                    setState(() {
                      _promoFeedback = '';
                    });
                  },
                ),
              ],
            ),
          ),
        if (_promoFeedback.isNotEmpty && cart.appliedPromoCode == null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _promoFeedback,
              style: GoogleFonts.outfit(
                color: _isPromoSuccess ? Colors.teal : Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
