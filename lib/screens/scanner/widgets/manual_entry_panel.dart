import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/config/app_environment.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import 'mock_scanner_helper.dart';

class ManualEntryPanel extends StatefulWidget {
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final Function(String) onBarcodeDetected;

  const ManualEntryPanel({
    super.key,
    required this.localization,
    required this.themeProvider,
    required this.onBarcodeDetected,
  });

  @override
  State<ManualEntryPanel> createState() => _ManualEntryPanelState();
}

class _ManualEntryPanelState extends State<ManualEntryPanel> {
  final TextEditingController _barcodeInputController = TextEditingController();

  @override
  void dispose() {
    _barcodeInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = widget.localization;
    final themeProvider = widget.themeProvider;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localization.translate('manual_barcode'),
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: themeProvider.isDarkMode ? Colors.black : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      controller: _barcodeInputController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.outfit(),
                      decoration: InputDecoration(
                        hintText: localization.translate('enter_barcode'),
                        hintStyle: GoogleFonts.outfit(color: Colors.grey.shade500, fontSize: 14),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  onPressed: () {
                    final barcode = _barcodeInputController.text.trim();
                    if (barcode.isNotEmpty) {
                      widget.onBarcodeDetected(barcode);
                      _barcodeInputController.clear();
                      FocusScope.of(context).unfocus();
                    }
                  },
                  child: Text(
                    localization.translate('apply'),
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (AppEnvironment.showQuickTestChips) ...[
              const SizedBox(height: 20),
              MockScannerHelper(
                localization: localization,
                themeProvider: themeProvider,
                onScanProduct: widget.onBarcodeDetected,
              ),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}
