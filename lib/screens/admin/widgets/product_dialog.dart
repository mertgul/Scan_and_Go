import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import 'product_form_dialog.dart';

void showAddEditProductDialog(BuildContext context, {Product? product, required VoidCallback onSaved}) {
  final localization = Provider.of<LocalizationProvider>(context, listen: false);
  final themeProvider = Provider.of<ThemeProvider>(context, listen: false);

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return ProductFormDialog(
        product: product,
        localization: localization,
        isDark: themeProvider.isDarkMode,
        onSaved: onSaved,
        parentContext: context,
      );
    },
  );
}
