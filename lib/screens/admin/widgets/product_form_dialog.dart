import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/product.dart';
import '../../../models/store.dart';
import '../../../core/utils/image_url_utils.dart';
import '../../../providers/localization_provider.dart';
import '../../../services/database_service.dart';
import '../../../services/admin_product_service.dart';
import '../../../core/network/rate_limiter.dart';

class ProductFormDialog extends StatefulWidget {
  final Product? product;
  final LocalizationProvider localization;
  final bool isDark;
  final VoidCallback onSaved;
  final BuildContext parentContext;

  const ProductFormDialog({
    super.key,
    this.product,
    required this.localization,
    required this.isDark,
    required this.onSaved,
    required this.parentContext,
  });

  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController barcodeCtrl;
  late TextEditingController nameEnCtrl;
  late TextEditingController nameTrCtrl;
  late TextEditingController descEnCtrl;
  late TextEditingController descTrCtrl;
  late TextEditingController catEnCtrl;
  late TextEditingController catTrCtrl;
  late TextEditingController priceCtrl;
  late TextEditingController costPriceCtrl;
  late TextEditingController discountPriceCtrl;
  late TextEditingController imageCtrl;
  late TextEditingController stockCtrl;
  bool isSearchingApi = false;
  bool requiresAgeCheck = false;
  bool hasSecurityTag = false;

  List<Store> allStores = [];
  List<String> selectedStoreIds = [];
  bool isLoadingStores = true;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    barcodeCtrl = TextEditingController(text: p?.barcode ?? '');
    nameEnCtrl = TextEditingController(text: p?.name ?? '');
    nameTrCtrl = TextEditingController(text: p?.turkishName ?? '');
    descEnCtrl = TextEditingController(text: p?.description ?? '');
    descTrCtrl = TextEditingController(text: p?.turkishDescription ?? '');
    catEnCtrl = TextEditingController(text: p?.category ?? '');
    catTrCtrl = TextEditingController(text: p?.turkishCategory ?? '');
    priceCtrl = TextEditingController(text: p?.price != null ? p!.price.toString() : '');
    costPriceCtrl = TextEditingController(text: p?.costPrice != null ? p!.costPrice.toString() : '');
    discountPriceCtrl = TextEditingController(text: p?.discountPrice != null ? p!.discountPrice.toString() : '');
    imageCtrl = TextEditingController(text: p?.imageUrl ?? '');
    stockCtrl = TextEditingController(text: p?.stockQuantity != null ? p!.stockQuantity.toString() : '10');
    requiresAgeCheck = p?.requiresAgeCheck ?? false;
    hasSecurityTag = p?.hasSecurityTag ?? false;
    _loadStores();
  }

  @override
  void dispose() {
    barcodeCtrl.dispose(); nameEnCtrl.dispose(); nameTrCtrl.dispose(); descEnCtrl.dispose(); descTrCtrl.dispose();
    catEnCtrl.dispose(); catTrCtrl.dispose(); priceCtrl.dispose(); costPriceCtrl.dispose();
    discountPriceCtrl.dispose(); imageCtrl.dispose(); stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStores() async {
    try {
      final stores = await DatabaseService.getStores();
      List<String> activeInStores = [];
      final p = widget.product;
      if (p != null) {
        for (var store in stores) {
          final doc = await FirebaseFirestore.instance.collection('stores').doc(store.id).collection('inventory').doc(p.id).get();
          if (doc.exists) activeInStores.add(store.id);
        }
      } else {
        activeInStores = stores.map((s) => s.id).toList();
      }

      if (mounted) {
        setState(() {
          allStores = stores;
          selectedStoreIds = activeInStores;
          isLoadingStores = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => isLoadingStores = false);
    }
  }

  Future<void> queryBarcodeApi() async {
    final barcode = barcodeCtrl.text.trim();
    if (barcode.isEmpty || barcode.length < 8) return;

    setState(() => isSearchingApi = true);
    try {
      final result = await AdminProductService.queryBarcodeApi(barcode);
      if (result != null && mounted) {
        setState(() {
          nameEnCtrl.text = result['name'] ?? '';
          nameTrCtrl.text = result['name'] ?? '';
          final brands = result['brands'] ?? '';
          descEnCtrl.text = brands.isNotEmpty ? 'Brand: $brands' : 'Imported';
          descTrCtrl.text = brands.isNotEmpty ? 'Marka: $brands' : 'İthal ürün';
          catEnCtrl.text = result['category'] ?? '';
          catTrCtrl.text = result['category'] ?? '';
          if ((result['imgUrl'] ?? '').isNotEmpty) imageCtrl.text = result['imgUrl']!;
        });
      }
    } on RateLimitExceededException catch (e) {
      if (mounted) {
        final isTr = widget.localization.isTurkish;
        final seconds = e.retryAfter.inSeconds.clamp(1, 60);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isTr
                  ? 'Barkod sorgusu sınırı aşıldı. Lütfen $seconds saniye sonra tekrar deneyin.'
                  : 'Barcode lookup limit reached. Please retry in $seconds seconds.',
            ),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSearchingApi = false);
    }
  }

  Future<void> saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => isSaving = true);
    final loc = widget.localization;
    
    try {
      final id = widget.product?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
      final p = Product(
        id: id,
        barcode: barcodeCtrl.text.trim(),
        name: nameEnCtrl.text.trim(),
        turkishName: nameTrCtrl.text.trim(),
        description: descEnCtrl.text.trim(),
        turkishDescription: descTrCtrl.text.trim(),
        price: double.parse(priceCtrl.text.trim().replaceAll(',', '.')),
        costPrice: double.parse(costPriceCtrl.text.trim().isEmpty ? '0.0' : costPriceCtrl.text.trim().replaceAll(',', '.')),
        discountPrice: discountPriceCtrl.text.trim().isEmpty ? null : double.parse(discountPriceCtrl.text.trim().replaceAll(',', '.')),
        imageUrl: normalizeImageUrl(imageCtrl.text),
        category: catEnCtrl.text.trim(),
        turkishCategory: catTrCtrl.text.trim(),
        stockQuantity: int.parse(stockCtrl.text.trim()),
        aisleX: widget.product?.aisleX,
        aisleY: widget.product?.aisleY,
        requiresAgeCheck: requiresAgeCheck,
        hasSecurityTag: hasSecurityTag,
      );

      final bool isPriceChanged = widget.product == null || widget.product!.price != p.price || widget.product!.discountPrice != p.discountPrice;

      await AdminProductService.saveProductToDatabase(
        product: p,
        originalProduct: widget.product,
        allStores: allStores,
        selectedStoreIds: selectedStoreIds,
      );

      if (isPriceChanged && widget.parentContext.mounted) {
        await AdminProductService.triggerEslWebhook(p, widget.product, loc, widget.parentContext);
      }
      
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(loc.isTurkish ? 'Hata' : 'Error'),
            content: Text(loc.isTurkish ? 'Ürün kaydedilirken hata oluştu: $e' : 'Failed to save product: $e'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(loc.isTurkish ? 'Tamam' : 'OK'))],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumeric = false,
    bool isInteger = false,
    bool isRequired = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: TextFormField(
        controller: controller,
        keyboardType: (isNumeric || isInteger) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (val) {
          if (isRequired && (val == null || val.trim().isEmpty)) return widget.localization.translate('required_field');
          if (val != null && val.trim().isNotEmpty) {
            if (isInteger && int.tryParse(val.trim()) == null) {
              return widget.localization.isTurkish ? 'Geçersiz tam sayı' : 'Invalid integer';
            } else if (isNumeric) {
              final normalized = val.trim().replaceAll(',', '.');
              if (double.tryParse(normalized) == null) {
                return widget.localization.isTurkish ? 'Geçersiz sayı formatı' : 'Invalid number format';
              }
            }
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.localization;
    return AlertDialog(
      backgroundColor: widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(widget.product == null ? loc.translate('add_product') : loc.translate('edit_product'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildField(controller: barcodeCtrl, label: loc.translate('barcode'), icon: Icons.qr_code)),
                    const SizedBox(width: 10),
                    isSearchingApi
                        ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16.0), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal)))
                        : TextButton.icon(
                            onPressed: isSaving ? null : queryBarcodeApi,
                            icon: const Icon(Icons.search, color: Colors.teal),
                            label: Text(loc.isTurkish ? 'Bul' : 'Find', style: GoogleFonts.outfit(color: Colors.teal)),
                          ),
                  ],
                ),
                _buildField(controller: nameEnCtrl, label: loc.translate('product_name_en'), icon: Icons.title),
                _buildField(controller: nameTrCtrl, label: loc.translate('product_name_tr'), icon: Icons.title),
                _buildField(controller: descEnCtrl, label: loc.translate('desc_en'), icon: Icons.description, isRequired: false),
                _buildField(controller: descTrCtrl, label: loc.translate('desc_tr'), icon: Icons.description, isRequired: false),
                _buildField(controller: catEnCtrl, label: loc.translate('category_en'), icon: Icons.category),
                _buildField(controller: catTrCtrl, label: loc.translate('category_tr'), icon: Icons.category),
                Row(
                  children: [
                    Expanded(child: _buildField(controller: priceCtrl, label: loc.translate('price'), icon: Icons.monetization_on, isNumeric: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildField(controller: costPriceCtrl, label: loc.translate('cost_price'), icon: Icons.money_off, isNumeric: true)),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _buildField(controller: discountPriceCtrl, label: loc.translate('discount_price'), icon: Icons.percent, isNumeric: true, isRequired: false)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildField(controller: stockCtrl, label: loc.isTurkish ? 'Stok Adeti' : 'Stock Quantity', icon: Icons.inventory, isInteger: true)),
                  ],
                ),
                _buildField(controller: imageCtrl, label: loc.translate('image_url'), icon: Icons.image, isRequired: false),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        title: Text(loc.isTurkish ? 'Yaş Sınırı (18+)' : 'Age Check (18+)', style: GoogleFonts.outfit(fontSize: 13)),
                        value: requiresAgeCheck,
                        contentPadding: EdgeInsets.zero,
                        onChanged: isSaving ? null : (val) => setState(() => requiresAgeCheck = val),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SwitchListTile(
                        title: Text(loc.isTurkish ? 'Güvenlik Alarmı' : 'Security Tag', style: GoogleFonts.outfit(fontSize: 13)),
                        value: hasSecurityTag,
                        contentPadding: EdgeInsets.zero,
                        onChanged: isSaving ? null : (val) => setState(() => hasSecurityTag = val),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(loc.isTurkish ? 'Eklenecek Şubeler' : 'Branches to Add', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14)),
                ),
                const SizedBox(height: 8),
                if (isLoadingStores)
                  const Padding(padding: EdgeInsets.all(12.0), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal))))
                else if (allStores.isEmpty)
                  Padding(padding: const EdgeInsets.all(8.0), child: Text(loc.isTurkish ? 'Kayıtlı şube bulunamadı.' : 'No branches found.', style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13)))
                else
                  ...allStores.map((store) {
                    final isChecked = selectedStoreIds.contains(store.id);
                    return CheckboxListTile(
                      title: Text(store.name, style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text(store.address, style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey)),
                      value: isChecked,
                      dense: true,
                      activeColor: Colors.teal,
                      contentPadding: EdgeInsets.zero,
                      onChanged: isSaving ? null : (val) {
                        setState(() {
                          if (val == true) {
                            selectedStoreIds.add(store.id);
                          } else {
                            selectedStoreIds.remove(store.id);
                          }
                        });
                      },
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: isSaving ? null : () => Navigator.pop(context), child: Text(loc.translate('cancel'), style: GoogleFonts.outfit(color: Colors.grey))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade600, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: isSaving ? null : saveProduct,
          child: isSaving
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(loc.translate('save'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
