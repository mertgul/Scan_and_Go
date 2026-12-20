import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';

class AdminDeleteDialog extends StatelessWidget {
  final Product product;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final VoidCallback onDeleteConfirmed;

  const AdminDeleteDialog({
    super.key,
    required this.product,
    required this.localization,
    required this.themeProvider,
    required this.onDeleteConfirmed,
  });

  static void show(
    BuildContext context, {
    required Product product,
    required LocalizationProvider localization,
    required ThemeProvider themeProvider,
    required VoidCallback onDeleteConfirmed,
  }) {
    showDialog(
      context: context,
      builder: (context) => AdminDeleteDialog(
        product: product,
        localization: localization,
        themeProvider: themeProvider,
        onDeleteConfirmed: onDeleteConfirmed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: themeProvider.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(localization.translate('delete_product'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      content: Text(
        '${localization.isTurkish ? product.turkishName : product.name}\n\n${localization.translate('delete_confirm')}',
        style: GoogleFonts.outfit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(localization.translate('no'), style: GoogleFonts.outfit(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () async {
            await DatabaseService.deleteProduct(product.id);
            if (context.mounted) Navigator.pop(context);
            onDeleteConfirmed();
          },
          child: Text(localization.translate('yes'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
