import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/localization_provider.dart';

class PaymentMethodSelector extends StatelessWidget {
  final bool payWithWallet;
  final bool isDarkMode;
  final LocalizationProvider localization;
  final Function(bool) onMethodSelected;

  const PaymentMethodSelector({
    super.key,
    required this.payWithWallet,
    required this.isDarkMode,
    required this.localization,
    required this.onMethodSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey.shade900 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => onMethodSelected(false),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: !payWithWallet ? Colors.teal : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  localization.isTurkish ? 'Kredi Kartı' : 'Credit Card',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: !payWithWallet ? Colors.white : (isDarkMode ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => onMethodSelected(true),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: payWithWallet ? Colors.teal : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  localization.isTurkish ? 'Cüzdanım' : 'My Wallet',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    color: payWithWallet ? Colors.white : (isDarkMode ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
