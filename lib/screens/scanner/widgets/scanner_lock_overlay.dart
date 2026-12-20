import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../store_selection_screen.dart';

class ScannerLockOverlay extends StatelessWidget {
  final LocalizationProvider localization;
  final ThemeProvider themeProvider;
  final CartProvider cart;
  final bool isStoreNull;

  const ScannerLockOverlay({
    super.key,
    required this.localization,
    required this.themeProvider,
    required this.cart,
    required this.isStoreNull,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = themeProvider.isDarkMode;
    final isTr = localization.isTurkish;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.grey[100],
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          localization.translate('scan'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isStoreNull ? Icons.store_outlined : Icons.lock_outline,
                size: 80,
                color: isStoreNull ? Colors.teal[600] : Colors.amber[800],
              ),
              const SizedBox(height: 16),
              Text(
                isStoreNull
                    ? (isTr ? 'Aktif Şube Seçilmedi' : 'No Active Store Selected')
                    : (isTr ? 'Katalog Görünümündesiniz' : 'You are in Catalog Mode'),
                style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
              ),
              const SizedBox(height: 8),
              Text(
                isStoreNull
                    ? (isTr
                        ? 'Alışverişe başlamak ve barkod taratmak için lütfen bir market şubesi seçin.'
                        : 'Please select a store branch to start shopping and scanning products.')
                    : (isTr
                        ? 'Şu an ${cart.activeStore?.name} şubesine fiziksel olarak uzak olduğunuz için barkod okutma ve sepet oluşturma kilitlidir. Fiyatları ve stokları "Ürünler" sekmesinden inceleyebilirsiniz.'
                        : 'Scanning is disabled because you are physically outside ${cart.activeStore?.name}. You can review product details under the Products tab.'),
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(color: Colors.grey[600], fontSize: 14),
              ),
              const SizedBox(height: 24),
              if (isStoreNull)
                ElevatedButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: Text(isTr ? 'Şube Seçin' : 'Select Store'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const StoreSelectionScreen()),
                    );
                  },
                )
              else
                OutlinedButton.icon(
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(isTr ? 'Şubeleri Değiştir / Konum Güncelle' : 'Change Store / GPS Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F766E),
                    side: const BorderSide(color: Color(0xFF0F766E)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const StoreSelectionScreen()),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
