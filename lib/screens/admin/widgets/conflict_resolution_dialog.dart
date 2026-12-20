import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/database_service.dart';

class ConflictResolutionDialog extends StatefulWidget {
  final Map<String, dynamic> conflict;
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final VoidCallback onResolved;

  const ConflictResolutionDialog({
    super.key,
    required this.conflict,
    required this.localization,
    required this.themeProvider,
    required this.onResolved,
  });

  static void show(
    BuildContext context, {
    required Map<String, dynamic> conflict,
    required LocalizationProvider localization,
    required ThemeProvider themeProvider,
    required VoidCallback onResolved,
  }) {
    showDialog(
      context: context,
      builder: (context) => ConflictResolutionDialog(
        conflict: conflict,
        localization: localization,
        themeProvider: themeProvider,
        onResolved: onResolved,
      ),
    );
  }

  @override
  State<ConflictResolutionDialog> createState() => _ConflictResolutionDialogState();
}

class _ConflictResolutionDialogState extends State<ConflictResolutionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _stockController = TextEditingController(text: '5');
  bool _isSaving = false;

  @override
  void dispose() {
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final newStock = int.parse(_stockController.text.trim());
    final type = widget.conflict['type'] as String;
    final productId = widget.conflict['id'] as String;

    try {
      if (type == 'global') {
        final localProduct = DatabaseService.getProductByBarcode(widget.conflict['barcode']);
        if (localProduct != null) {
          final updatedProduct = Product(
            id: localProduct.id,
            barcode: localProduct.barcode,
            name: localProduct.name,
            turkishName: localProduct.turkishName,
            description: localProduct.description,
            turkishDescription: localProduct.turkishDescription,
            price: localProduct.price,
            costPrice: localProduct.costPrice,
            imageUrl: localProduct.imageUrl,
            category: localProduct.category,
            turkishCategory: localProduct.turkishCategory,
            discountPrice: localProduct.discountPrice,
            stockQuantity: newStock,
          );
          await DatabaseService.updateProduct(updatedProduct);
        }
      } else if (type == 'store') {
        final storeId = widget.conflict['storeId'] as String;
        await DatabaseService.updateStoreInventoryStock(storeId, productId, newStock);
      }
      
      if (mounted) {
        Navigator.pop(context);
        widget.onResolved();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.teal.shade700,
            content: Text(
              widget.localization.isTurkish 
                  ? 'Stok başarıyla güncellendi ve çakışma çözüldü.' 
                  : 'Stock successfully updated and conflict resolved.',
              style: GoogleFonts.outfit(color: Colors.white),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(
              widget.localization.isTurkish ? 'Hata oluştu: $e' : 'Error: $e',
              style: GoogleFonts.outfit(color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeProvider.isDarkMode;
    final conflict = widget.conflict;
    final isTr = widget.localization.isTurkish;
    final productName = isTr ? conflict['turkishName'] : conflict['name'];

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.sync_problem, color: Colors.amber, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isTr ? 'Stok Çakışmasını Düzelt' : 'Resolve Stock Conflict',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTr 
                    ? 'Çevrimdışı satışın eşleşmesi sonucu stok sıfırın altına düşmüştür. Lütfen raftaki fiziksel stok adetini girin.' 
                    : 'Offline sync resulted in negative stock. Please enter the actual physical stock quantity on the shelves.',
                style: GoogleFonts.outfit(fontSize: 14, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              _buildDetailRow(isTr ? 'Ürün:' : 'Product:', productName, isDark),
              _buildDetailRow(isTr ? 'Barkod:' : 'Barcode:', conflict['barcode'], isDark),
              _buildDetailRow(isTr ? 'Konum:' : 'Location:', conflict['storeName'], isDark),
              _buildDetailRow(
                isTr ? 'Mevcut Stok:' : 'Current Stock:', 
                '${conflict['stockQuantity']} (${isTr ? 'Eksiye Düşmüş' : 'Negative'})', 
                isDark, 
                valueColor: Colors.redAccent,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _stockController,
                keyboardType: TextInputType.number,
                style: GoogleFonts.outfit(),
                decoration: InputDecoration(
                  labelText: isTr ? 'Fiziksel Stok Adeti' : 'Physical Stock Count',
                  labelStyle: GoogleFonts.outfit(color: Colors.teal),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.teal, width: 2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return isTr ? 'Lütfen bir stok girin' : 'Please enter stock count';
                  }
                  final n = int.tryParse(value.trim());
                  if (n == null) return isTr ? 'Geçerli bir sayı girin' : 'Please enter a valid number';
                  if (n < 0) return isTr ? 'Stok eksi olamaz' : 'Stock cannot be negative';
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(isTr ? 'İptal' : 'Cancel', style: GoogleFonts.outfit(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal.shade600,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(isTr ? 'Stoku Güncelle' : 'Update Stock', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, bool isDark, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.grey.shade500 : Colors.grey.shade700,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                color: valueColor ?? (isDark ? Colors.white : Colors.blueGrey.shade900),
                fontWeight: valueColor != null ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
