import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/market_screen_palettes.dart';
import '../../models/store.dart';
import '../../services/geofence_service.dart';

class StoreSelectionListView extends StatelessWidget {
  final List<Store> stores;
  final Position? currentPosition;
  final ValueChanged<Store> onEnterStore;
  final ValueChanged<Store> onOpenExternalMap;

  const StoreSelectionListView({
    super.key,
    required this.stores,
    required this.currentPosition,
    required this.onEnterStore,
    required this.onOpenExternalMap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = MarketScreenPalettes.store;

    if (stores.isEmpty) {
      return Center(
        child: Text(
          'Kayıtlı şube bulunamadı.',
          style: GoogleFonts.outfit(color: AppColors.textSecondary(isDark)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: stores.length,
      itemBuilder: (context, index) {
        final store = stores[index];
        double? distance;

        if (currentPosition != null) {
          distance = GeofenceService.getDistanceToStore(currentPosition!, store);
        }

        final bool isNearby = distance != null && distance <= store.radiusInMeters;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: MarketScreenPalettes.cardBg(isDark),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: MarketScreenPalettes.cardBorder(isDark)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isNearby
                          ? MarketScreenPalettes.cart.softBg(isDark)
                          : palette.softBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.storefront_rounded,
                      color: isNearby
                          ? MarketScreenPalettes.cart.accent
                          : palette.accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.name,
                          style: GoogleFonts.outfit(
                            color: AppColors.textPrimary(isDark),
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          store.address,
                          style: GoogleFonts.outfit(
                            color: AppColors.textSecondary(isDark),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (distance != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isNearby
                            ? MarketScreenPalettes.cart.softBg(isDark)
                            : palette.softBg(isDark),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        distance < 1000
                            ? '${distance.toStringAsFixed(0)} m'
                            : '${(distance / 1000).toStringAsFixed(1)} km',
                        style: GoogleFonts.outfit(
                          color: isNearby
                              ? MarketScreenPalettes.cart.chipText(isDark)
                              : palette.chipText(isDark),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      icon: Icon(
                        isNearby
                            ? Icons.shopping_basket_outlined
                            : Icons.menu_book_outlined,
                        size: 18,
                      ),
                      label: Text(
                        isNearby ? 'Alışverişe Başla' : 'Katalog Olarak İncele',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isNearby
                            ? MarketScreenPalettes.cart.accent
                            : palette.accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => onEnterStore(store),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: Text(
                        'Haritada Aç',
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.accent,
                        side: BorderSide(color: palette.accent.withValues(alpha: 0.6)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => onOpenExternalMap(store),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
