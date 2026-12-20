import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../providers/localization_provider.dart';

class BasketAuditScanner extends StatefulWidget {
  final LocalizationProvider localization;

  const BasketAuditScanner({super.key, required this.localization});

  @override
  State<BasketAuditScanner> createState() => _BasketAuditScannerState();
}

class _BasketAuditScannerState extends State<BasketAuditScanner> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          widget.localization.isTurkish ? 'Ürün Barkodu Okut' : 'Scan Product Barcode',
          style: GoogleFonts.outfit(color: Colors.white),
        ),
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                Navigator.pop(context, barcodes.first.rawValue);
              }
            },
          ),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.teal, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Text(
              widget.localization.isTurkish 
                  ? 'Kamerayı doğrulamak istediğiniz ürünün barkoduna hizalayın.'
                  : 'Align the camera with the barcode of the product to verify.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
            ),
          )
        ],
      ),
    );
  }
}
