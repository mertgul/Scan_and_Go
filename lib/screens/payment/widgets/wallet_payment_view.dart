import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../providers/auth_provider.dart';
import '../../../../providers/cart_provider.dart';
import '../../../../providers/localization_provider.dart';
import '../../../../providers/theme_provider.dart';
import '../../../../providers/currency_provider.dart';

class WalletPaymentView extends StatelessWidget {
  final AuthProvider auth;
  final CartProvider cart;
  final LocalizationProvider loc;
  final ThemeProvider themeProvider;
  final double? customPayableAmount;

  const WalletPaymentView({
    super.key,
    required this.auth,
    required this.cart,
    required this.loc,
    required this.themeProvider,
    this.customPayableAmount,
  });

  @override
  Widget build(BuildContext context) {
    final currency = Provider.of<CurrencyProvider>(context);
    final totalToPay = customPayableAmount ?? cart.total;
    final hasEnough = auth.balance >= totalToPay;
    return Container(
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: themeProvider.isDarkMode
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                )
              ],
      ),
      child: Column(
        children: [
          Icon(Icons.account_balance_wallet, size: 64, color: Colors.teal.shade600),
          const SizedBox(height: 16),
          Text(
            loc.isTurkish ? 'Cüzdan Bakiyeniz' : 'Your Wallet Balance',
            style: GoogleFonts.outfit(color: Colors.grey, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            currency.format(auth.balance),
            style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.teal.shade600),
          ),
          const SizedBox(height: 20),
          Divider(color: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.grey.shade200),
          const SizedBox(height: 20),
          if (!hasEnough) ...[
            Text(
              loc.isTurkish ? 'Yetersiz Bakiye!' : 'Insufficient Balance!',
              style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              loc.isTurkish
                  ? 'Lütfen profil sekmesinden cüzdanınıza bakiye yükleyin.'
                  : 'Please load balance into your wallet from the profile tab.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12),
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle, color: Colors.teal, size: 20),
                const SizedBox(width: 8),
                Text(
                  loc.isTurkish ? 'Bakiye ödeme için yeterli.' : 'Balance is sufficient for payment.',
                  style: GoogleFonts.outfit(color: Colors.teal, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ]
        ],
      ),
    );
  }
}
