import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/cart_item.dart';
import '../../../providers/localization_provider.dart';

class RefundRequestInputs extends StatelessWidget {
  final List<CartItem> refundList;
  final CartItem? selectedItem;
  final int selectedQuantity;
  final String selectedReason;
  final TextEditingController detailsController;
  final LocalizationProvider localization;
  final bool isDark;
  final Color cardColor;
  final ValueChanged<CartItem?> onItemChanged;
  final ValueChanged<int?> onQuantityChanged;
  final ValueChanged<String?> onReasonChanged;
  final int Function(CartItem) getRemainingQuantity;

  const RefundRequestInputs({
    super.key,
    required this.refundList,
    required this.selectedItem,
    required this.selectedQuantity,
    required this.selectedReason,
    required this.detailsController,
    required this.localization,
    required this.isDark,
    required this.cardColor,
    required this.onItemChanged,
    required this.onQuantityChanged,
    required this.onReasonChanged,
    required this.getRemainingQuantity,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localization.isTurkish ? 'Hatalı veya İade Edilecek Ürün' : 'Incorrect or Returnable Item',
          style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<CartItem>(
              value: selectedItem,
              hint: Text(
                localization.isTurkish ? 'Bir ürün seçin...' : 'Select an item...',
                style: GoogleFonts.outfit(color: Colors.grey),
              ),
              isExpanded: true,
              dropdownColor: cardColor,
              items: refundList.map((item) {
                final remaining = getRemainingQuantity(item);
                final name = localization.isTurkish ? item.product.turkishName : item.product.name;
                return DropdownMenuItem<CartItem>(
                  value: item,
                  child: Text(
                    '$name ($remaining adet iade edilebilir)',
                    style: GoogleFonts.outfit(),
                  ),
                );
              }).toList(),
              onChanged: onItemChanged,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (selectedItem != null) ...[
          Row(
            children: [
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localization.translate('refund_quantity'),
                      style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: selectedQuantity,
                          dropdownColor: cardColor,
                          isExpanded: true,
                          items: List.generate(
                            getRemainingQuantity(selectedItem!), 
                            (index) => index + 1
                          ).map((qty) {
                            return DropdownMenuItem<int>(
                              value: qty,
                              child: Text(
                                qty.toString(),
                                style: GoogleFonts.outfit(),
                              ),
                            );
                          }).toList(),
                          onChanged: onQuantityChanged,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localization.translate('refund_reason'),
                      style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedReason,
                          dropdownColor: cardColor,
                          isExpanded: true,
                          items: [
                            'reason_wrong_price',
                            'reason_damaged',
                            'reason_wrong_product',
                            'reason_other',
                          ].map((key) {
                            return DropdownMenuItem<String>(
                              value: key,
                              child: Text(
                                localization.translate(key),
                                style: GoogleFonts.outfit(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: onReasonChanged,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            localization.translate('refund_description'),
            style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: detailsController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: localization.isTurkish 
                  ? 'Lütfen detayları belirtin (İsteğe bağlı)...'
                  : 'Please describe the issue (Optional)...',
              fillColor: cardColor,
            ),
            style: GoogleFonts.outfit(),
          ),
        ],
      ],
    );
  }
}
