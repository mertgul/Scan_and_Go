import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/coupon.dart';
import '../../../services/database_service.dart';
import '../../../providers/localization_provider.dart';

class CouponsTab extends StatefulWidget {
  final List<Coupon> coupons;
  final bool isDark;
  final LocalizationProvider localization;
  final VoidCallback onRefresh;

  const CouponsTab({
    super.key,
    required this.coupons,
    required this.isDark,
    required this.localization,
    required this.onRefresh,
  });

  @override
  State<CouponsTab> createState() => _CouponsTabState();
}

class _CouponsTabState extends State<CouponsTab> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _percentController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    _percentController.dispose();
    super.dispose();
  }

  void _showAddCouponDialog() {
    _codeController.clear();
    _percentController.clear();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            widget.localization.isTurkish ? 'Kupon Ekle' : 'Add Coupon',
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: widget.localization.isTurkish ? 'Kupon Kodu' : 'Coupon Code',
                      hintText: 'E.g. SAVE30',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return widget.localization.translate('required_field');
                      if (widget.coupons.any((c) => c.code == val.trim().toUpperCase())) {
                        return widget.localization.isTurkish ? 'Bu kupon zaten mevcut' : 'Coupon already exists';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _percentController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: widget.localization.isTurkish ? 'İndirim Oranı (%)' : 'Discount Percent (%)',
                      hintText: 'E.g. 25',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return widget.localization.translate('required_field');
                      final percent = double.tryParse(val);
                      if (percent == null || percent <= 0 || percent > 100) {
                        return widget.localization.isTurkish ? 'Geçersiz oran (1-100)' : 'Invalid percent (1-100)';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(widget.localization.translate('cancel'), style: GoogleFonts.outfit(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                if (_formKey.currentState!.validate()) {
                  final code = _codeController.text.trim().toUpperCase();
                  final percent = double.parse(_percentController.text) / 100.0;
                  final newCoupon = Coupon(code: code, discountPercent: percent);

                  final navigator = Navigator.of(context);
                  await DatabaseService.addCoupon(newCoupon);
                  navigator.pop();
                  widget.onRefresh();
                }
              },
              child: Text(widget.localization.translate('save'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  widget.localization.isTurkish ? 'Mevcut Kuponlar' : 'Active Coupons',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showAddCouponDialog,
                icon: const Icon(Icons.add, size: 18),
                label: Text(widget.localization.isTurkish ? 'Kupon Ekle' : 'Add Coupon'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: widget.coupons.isEmpty
              ? Center(
                  child: Text(
                    widget.localization.isTurkish ? 'Kupon bulunamadı' : 'No coupons found',
                    style: GoogleFonts.outfit(color: Colors.grey, fontSize: 16),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: widget.coupons.length,
                  itemBuilder: (context, index) {
                    final coupon = widget.coupons[index];
                    final pct = (coupon.discountPercent * 100).toStringAsFixed(0);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      color: widget.isDark ? const Color(0xFF1E293B) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: widget.isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.local_offer, color: Colors.amber),
                        ),
                        title: Text(
                          coupon.code,
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        subtitle: Text(
                          widget.localization.isTurkish
                              ? '%$pct İndirim Oranı'
                              : '$pct% Discount Rate',
                          style: GoogleFonts.outfit(color: Colors.grey.shade500),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                title: Text(widget.localization.isTurkish ? 'Kuponu Sil' : 'Delete Coupon'),
                                content: Text(
                                  widget.localization.isTurkish
                                      ? '${coupon.code} kuponunu silmek istediğinize emin misiniz?'
                                      : 'Are you sure you want to delete coupon ${coupon.code}?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, false),
                                    child: Text(widget.localization.translate('no')),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, true),
                                    child: Text(
                                      widget.localization.translate('yes'),
                                      style: const TextStyle(color: Colors.redAccent),
                                    ),
                                  ),
                                ],
                              ),
                            );

                            if (confirm == true) {
                              await DatabaseService.deleteCoupon(coupon.code);
                              widget.onRefresh();
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
