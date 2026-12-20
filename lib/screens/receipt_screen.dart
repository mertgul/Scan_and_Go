import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/receipt.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import 'receipt/widgets/digital_receipt_card.dart';
import 'receipt/widgets/refund_dispute_section.dart';
import 'receipt/widgets/dynamic_exit_card.dart';
import '../services/gate_security_token_service.dart';
import '../services/pdf_service.dart';

class ReceiptScreen extends StatelessWidget {
  final Receipt receipt;
  final bool fromHistory;

  const ReceiptScreen({super.key, required this.receipt, this.fromHistory = false});

  void _shareReceipt(BuildContext context, LocalizationProvider localization) {
    final buffer = StringBuffer();
    final dateStr = '${receipt.date.day}.${receipt.date.month}.${receipt.date.year} ${receipt.date.hour}:${receipt.date.minute.toString().padLeft(2, '0')}';
    
    buffer.writeln('===================================');
    buffer.writeln('       SCAN & GO DIGITAL RECEIPT   ');
    buffer.writeln('===================================');
    buffer.writeln('${localization.translate('receipt_id_label')}: ${receipt.id}');
    buffer.writeln('${localization.translate('date_label')}: $dateStr');
    buffer.writeln('-----------------------------------');
    
    for (var item in receipt.items) {
      final name = localization.isTurkish ? item.product.turkishName : item.product.name;
      buffer.writeln('$name (x${item.quantity}) - ${item.totalOriginalPrice.toStringAsFixed(2)} TL');
    }
    
    buffer.writeln('-----------------------------------');
    buffer.writeln('${localization.translate('subtotal')}: ${receipt.subtotal.toStringAsFixed(2)} TL');
    if (receipt.savings > 0) buffer.writeln('${localization.translate('discount')}: -${receipt.savings.toStringAsFixed(2)} TL');
    buffer.writeln('${localization.translate('tax')}: ${receipt.tax.toStringAsFixed(2)} TL');
    buffer.writeln('${localization.translate('total')}: ${receipt.totalAmount.toStringAsFixed(2)} TL');
    buffer.writeln('-----------------------------------');
    buffer.writeln('${localization.translate('payment_method_label')}: ${receipt.paymentMethod}');
    buffer.writeln('===================================');
    buffer.writeln(localization.translate('thank_you_shopping'));

    Share.share(
      buffer.toString(),
      subject: localization.translate('digital_receipt_subject'),
    );
  }

  void _emailInvoice(BuildContext context, LocalizationProvider localization, AuthProvider auth) {
    final email = auth.email ?? (localization.isTurkish ? 'musteri@scanandgo.com' : 'customer@scanandgo.com');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.teal.shade800,
        content: Row(
          children: [
            const Icon(Icons.mark_email_read, color: Colors.tealAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                localization.isTurkish
                    ? 'GİB E-Arşiv Faturanız $email adresine başarıyla iletildi.'
                    : 'Official GİB E-Invoice sent to $email successfully.',
                style: GoogleFonts.outfit(),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          fromHistory ? localization.translate('receipt_details') : localization.translate('exit_code'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: fromHistory,
        leading: fromHistory 
            ? IconButton(
                icon: Icon(Icons.arrow_back, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        actions: [
          IconButton(
            icon: Icon(Icons.picture_as_pdf_outlined, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
            tooltip: localization.translate('pdf_download_print'),
            onPressed: () => PdfService.generateAndPrintReceipt(receipt, localization),
          ),
          IconButton(
            icon: Icon(Icons.mark_email_read_outlined, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
            tooltip: localization.isTurkish ? 'E-Fatura E-posta ile Gönder' : 'Email E-Invoice',
            onPressed: () => _emailInvoice(context, localization, auth),
          ),
          IconButton(
            icon: Icon(Icons.share_outlined, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
            onPressed: () => _shareReceipt(context, localization),
          ),
          IconButton(
            icon: Icon(Icons.close, color: themeProvider.isDarkMode ? Colors.white : Colors.blueGrey.shade900),
            onPressed: () {
              if (fromHistory) {
                Navigator.pop(context);
              } else {
                Navigator.popUntil(context, (route) => route.isFirst);
              }
            },
          )
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('receipts').doc(receipt.id).snapshots(),
        builder: (context, receiptSnapshot) {
          final receiptData = receiptSnapshot.data?.data();
          final String auditStatus = receiptData?['auditStatus'] ?? receipt.auditStatus;
          final String currentQrData = receiptData?['qrData'] ?? receipt.qrData;

          final expiryTimestamp = GateSecurityTokenService.extractExpiryTimestamp(currentQrData);
          final bool isExpired = expiryTimestamp != null &&
              expiryTimestamp < DateTime.now().millisecondsSinceEpoch;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
            child: Column(
              children: [
                if (receiptSnapshot.hasError) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.amber, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            localization.isTurkish
                                ? 'Canlı fiş durumu alınamadı; yerel kayıt gösteriliyor.'
                                : 'Could not sync live receipt status; showing local copy.',
                            style: GoogleFonts.outfit(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!fromHistory) ...[
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: Colors.teal.shade50, shape: BoxShape.circle),
                          child: Icon(Icons.check_circle, color: Colors.teal.shade600, size: 54),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          localization.translate('payment_complete_title'),
                          style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.teal.shade700),
                        ),
                        Text('ID: ${receipt.id}', style: GoogleFonts.shareTechMono(color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                DigitalReceiptCard(receipt: receipt, localization: localization, themeProvider: themeProvider),
                const SizedBox(height: 30),
                if (!fromHistory) ...[
                  DynamicExitCard(receipt: receipt, localization: localization, themeProvider: themeProvider, auditStatus: auditStatus, currentQrData: currentQrData, isExpired: isExpired),
                  const SizedBox(height: 30),
                ],
                if (fromHistory) ...[
                  RefundDisputeSection(receipt: receipt, localization: localization, themeProvider: themeProvider, auth: auth),
                  const SizedBox(height: 30),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeProvider.isDarkMode ? Colors.grey.shade800 : Colors.blueGrey.shade900,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () {
                      if (fromHistory) {
                        Navigator.pop(context);
                      } else {
                        Navigator.popUntil(context, (route) => route.isFirst);
                      }
                    },
                    child: Text(localization.translate('done'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}
