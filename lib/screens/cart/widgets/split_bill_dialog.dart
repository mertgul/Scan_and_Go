import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/shared_cart_provider.dart';
import '../../../providers/localization_provider.dart';

class SplitBillDialog extends StatefulWidget {
  final SharedCartProvider sharedCart;
  final LocalizationProvider localization;

  const SplitBillDialog({
    super.key,
    required this.sharedCart,
    required this.localization,
  });

  @override
  State<SplitBillDialog> createState() => _SplitBillDialogState();
}

class _SplitBillDialogState extends State<SplitBillDialog> {
  String _selectedType = 'equal'; // 'single', 'equal', 'itemized'

  @override
  Widget build(BuildContext context) {
    final loc = widget.localization;
    final sc = widget.sharedCart;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        loc.isTurkish ? 'Hesap Bölüşme Yöntemi' : 'Choose Split Bill Option',
        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildOptionCard(
                type: 'equal',
                title: loc.isTurkish ? 'Eşit Bölüşüm' : 'Equal Split',
                subtitle: loc.isTurkish
                    ? 'Sepet tutarı gruptaki herkese eşit olarak paylaştırılır.'
                    : 'Cart total is split equally among all active members.',
                icon: Icons.pie_chart,
              ),
              const SizedBox(height: 12),
              _buildOptionCard(
                type: 'itemized',
                title: loc.isTurkish ? 'Kendi Eklediğini Öde' : 'Pay by Items Added',
                subtitle: loc.isTurkish
                    ? 'Herkes kendi okutup sepete eklediği ürünlerin tutarını öder.'
                    : 'Each member pays only for items they personally added.',
                icon: Icons.shopping_bag_outlined,
              ),
              const SizedBox(height: 12),
              _buildOptionCard(
                type: 'single',
                title: loc.isTurkish ? 'Tek Kişi Ödesin' : 'Single Payer',
                subtitle: loc.isTurkish
                    ? 'Grup kurucusu tüm alışveriş tutarını tek seferde öder.'
                    : 'The group creator pays for the entire shopping cart total.',
                icon: Icons.person_outline,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(loc.translate('cancel'), style: GoogleFonts.outfit(color: Colors.grey)),
        ),
        Semantics(
          button: true,
          label: loc.isTurkish ? 'Seçili yöntemle ödemeyi başlat' : 'Start payment with selected split method',
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              await sc.setSplitTypeAndCheckOut(_selectedType);
            },
            child: Text(
              loc.isTurkish ? 'Ödemeyi Başlat' : 'Start Payment',
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionCard({
    required String type,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedType == type;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title. $subtitle. ${isSelected ? (widget.localization.isTurkish ? "Seçili" : "Selected") : ""}',
      child: InkWell(
        onTap: () => setState(() => _selectedType = type),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? Colors.teal.withValues(alpha: 0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? Colors.teal.shade500 : Colors.grey.shade200,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: isSelected ? Colors.teal.shade600 : Colors.grey, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isSelected ? Colors.teal.shade700 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
