import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import '../../../providers/localization_provider.dart';
import 'products/widgets/product_tab_tile.dart';

class ProductsTab extends StatefulWidget {
  final List<Product> products;
  final bool isDark;
  final LocalizationProvider localization;
  final Function(Product) onEditProduct;
  final Function(Product)? onDeleteProduct;

  const ProductsTab({
    super.key,
    required this.products,
    required this.isDark,
    required this.localization,
    required this.onEditProduct,
    this.onDeleteProduct,
  });

  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredProducts = widget.products.where((p) {
      if (_searchQuery.isEmpty) return true;
      final query = _searchQuery.toLowerCase();
      final name = widget.localization.isTurkish ? p.turkishName : p.name;
      final category = widget.localization.isTurkish ? p.turkishCategory : p.category;
      return name.toLowerCase().contains(query) ||
          category.toLowerCase().contains(query) ||
          p.barcode.contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Container(
            decoration: BoxDecoration(
              color: widget.isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: widget.isDark ? Colors.grey.shade800 : Colors.grey.shade200),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: widget.localization.translate('search_hint'),
                hintStyle: GoogleFonts.outfit(color: Colors.grey.shade500),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              ),
            ),
          ),
        ),
        Expanded(
          child: filteredProducts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        widget.localization.translate('not_found'),
                        style: GoogleFonts.outfit(fontSize: 16, color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredProducts.length,
                  itemBuilder: (context, index) {
                    final product = filteredProducts[index];
                    return ProductTabTile(
                      product: product,
                      isDark: widget.isDark,
                      localization: widget.localization,
                      onEditProduct: widget.onEditProduct,
                      onDeleteProduct: widget.onDeleteProduct,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
