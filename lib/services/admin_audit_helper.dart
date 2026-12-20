import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/receipt.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/admin/basket_audit_screen.dart';
import 'gate_security_token_service.dart';

class AdminAuditHelper {
  static Future<void> openAuditScanner({
    required BuildContext context,
    required LocalizationProvider localization,
    required ThemeProvider themeProvider,
  }) async {
    final MobileScannerController scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );

    final scannedQr = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: Text(
            localization.isTurkish ? 'Müşteri Geçiş Kodu Okut' : 'Scan Customer Gate QR',
            style: GoogleFonts.outfit(color: Colors.white),
          ),
          backgroundColor: Colors.black,
          iconTheme: const IconThemeData(color: Colors.white),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(ctx),
          ),
        ),
        body: Stack(
          children: [
            MobileScanner(
              controller: scannerController,
              onDetect: (capture) {
                final List<Barcode> barcodes = capture.barcodes;
                if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                  Navigator.pop(ctx, barcodes.first.rawValue);
                }
              },
            ),
            Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.teal, width: 3),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    scannerController.dispose();
    if (scannedQr == null) return;

    // Kriptografik İmza, Kalıcı Replay-Attack ve Süre Doğrulaması
    final validation = await GateSecurityTokenService.verifyGateTokenAsync(scannedQr);
    if (!validation.isValid) {
      if (context.mounted) {
        String title = localization.isTurkish ? 'Geçersiz QR Kod' : 'Invalid QR Code';
        if (validation.status == GateTokenStatus.invalidSignature) {
          title = localization.isTurkish ? 'Güvenlik İmzası Geçersiz' : 'Invalid Security Signature';
        } else if (validation.status == GateTokenStatus.alreadyConsumed) {
          title = localization.isTurkish ? 'Tekrar Kullanım Engellendi' : 'Replay Attack Prevented';
        } else if (validation.status == GateTokenStatus.expired) {
          title = localization.isTurkish ? 'Süresi Dolan Kod' : 'Expired Code';
        }

        _showErrorDialog(context, title: title, content: validation.errorMessage);
      }
      return;
    }

    final String receiptId = validation.receiptId;

    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: CircularProgressIndicator(color: Colors.teal)),
      );
    }

    try {
      final docRef = FirebaseFirestore.instance.collection('receipts').doc(receiptId);
      final docSnap = await docRef.get();
      
      if (context.mounted) Navigator.pop(context); // close loader

      if (!docSnap.exists) {
        if (context.mounted) {
          _showErrorDialog(
            context,
            title: localization.isTurkish ? 'Fiş Bulunamadı' : 'Receipt Not Found',
            content: localization.isTurkish
                ? 'ID: $receiptId olan fiş veritabanında bulunamadı.'
                : 'Receipt with ID: $receiptId was not found in Firestore.',
          );
        }
        return;
      }

      final receiptData = docSnap.data();
      if (receiptData == null) return;
      final scannedReceipt = Receipt.fromJson(receiptData);

      if (scannedReceipt.auditStatus == 'pending') {
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BasketAuditScreen(
                receipt: scannedReceipt,
                localization: localization,
                themeProvider: themeProvider,
              ),
            ),
          );
        }
      } else if (scannedReceipt.auditStatus == 'approved') {
        if (context.mounted) {
          _showErrorDialog(
            context,
            title: localization.isTurkish ? 'Doğrulanmış Fiş' : 'Verified Receipt',
            content: localization.isTurkish
                ? 'Bu sepet zaten doğrulandı. Müşteri çıkış yapabilir.'
                : 'This basket has already been verified. Customer is clear to exit.',
          );
        }
      } else {
        if (context.mounted) {
          _showErrorDialog(
            context,
            title: localization.isTurkish ? 'Denetim Gerekmiyor' : 'No Audit Required',
            content: localization.isTurkish
                ? 'Bu alışveriş fişi için rastgele denetim tetiklenmemiş. Müşteri çıkış yapabilir.'
                : 'No random audit is required for this receipt. Customer is clear to exit.',
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // close loader
        _showErrorDialog(context, title: 'Hata', content: e.toString());
      }
    }
  }

  static void _showErrorDialog(BuildContext context, {required String title, required String content}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Text(content, style: GoogleFonts.outfit()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tamam'),
          )
        ],
      ),
    );
  }
}
