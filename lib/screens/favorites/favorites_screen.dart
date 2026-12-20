import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/market_screen_palettes.dart';
import '../../models/product.dart';
import '../../providers/cart_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/share_payload_service.dart';
import '../../widgets/app_cached_image.dart';
import '../widgets/qr_import_screen.dart';
import '../widgets/share_qr_dialog.dart';

/// Kullanıcının favori ürünlerini listeleyen ve QR ile paylaşan ekran.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  Future<void> _shareQr(
    BuildContext context,
    FavoritesProvider favorites,
    LocalizationProvider loc,
    ThemeProvider theme,
  ) async {
    final products = favorites.products;
    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('no_items_to_share'))),
      );
      return;
    }

    final payload = SharePayloadService.encodeFavorites(favorites.barcodes);
    final names = products
        .map((product) => '• ${loc.isTurkish ? product.turkishName : product.name}')
        .join('\n');
    final shareText = '${loc.translate('favorites_share_text_header')}\n$names\n\n'
        '${loc.translate('favorites_share_text_footer')}\n$payload';

    await showDialog<void>(
      context: context,
      builder: (_) => ShareQrDialog(
        title: loc.translate('favorites_share_qr'),
        subtitle: loc.translate('favorites_qr_subtitle'),
        payload: payload,
        shareText: shareText,
        localization: loc,
        themeProvider: theme,
      ),
    );
  }

  Future<void> _importQr(
    BuildContext context,
    FavoritesProvider favorites,
    LocalizationProvider loc,
    ThemeProvider theme,
  ) async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => QrImportScreen(
          title: loc.translate('favorites_import_qr'),
          hint: loc.translate('qr_scan_hint'),
          localization: loc,
          themeProvider: theme,
        ),
      ),
    );
    if (raw == null || !context.mounted) return;

    final payload = SharePayloadService.decode(raw);
    if (payload == null || payload.type != SharePayloadType.favorites) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('list_import_invalid'))),
      );
      return;
    }

    final added = await favorites.importBarcodes(payload.items.map((item) => item.barcode));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? loc.translate('favorites_added', params: {'count': '$added'})
              : loc.translate('list_import_result', params: {'added': '0', 'missing': '0'}),
        ),
      ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    FavoritesProvider favorites,
    LocalizationProvider loc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.translate('clear_favorites')),
        content: Text(loc.translate('clear_favorites_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(loc.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(loc.translate('delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await favorites.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorites = Provider.of<FavoritesProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final isDark = theme.isDarkMode;
    final products = favorites.products;
    final palette = MarketScreenPalettes.favorites;

    return Scaffold(
      backgroundColor: MarketScreenPalettes.pageBg(isDark),
      appBar: AppBar(
        title: Text(
          loc.translate('favorites'),
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: AppColors.textPrimary(isDark),
          ),
        ),
        backgroundColor: MarketScreenPalettes.cardBg(isDark),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary(isDark)),
        actions: [
          if (products.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: palette.softBg(isDark),
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconButton(
                tooltip: loc.translate('favorites_share_qr'),
                icon: Icon(Icons.qr_code_2, color: palette.accent, size: 20),
                onPressed: () => _shareQr(context, favorites, loc, theme),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: MarketScreenPalettes.softInputBg(isDark),
              borderRadius: BorderRadius.circular(10),
            ),
            child: IconButton(
              tooltip: loc.translate('favorites_import_qr'),
              icon: Icon(Icons.qr_code_scanner, color: AppColors.textPrimary(isDark), size: 20),
              onPressed: () => _importQr(context, favorites, loc, theme),
            ),
          ),
          if (products.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'clear') _confirmClear(context, favorites, loc);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'clear',
                  child: Text(loc.translate('clear_favorites')),
                ),
              ],
            ),
        ],
      ),
      body: products.isEmpty
          ? _buildEmptyState(context, loc, theme, favorites)
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final product = products[index];
                return _buildFavoriteTile(
                  context,
                  product,
                  favorites,
                  cart,
                  loc,
                  isDark,
                );
              },
            ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    LocalizationProvider loc,
    ThemeProvider theme,
    FavoritesProvider favorites,
  ) {
    final isDark = theme.isDarkMode;
    final palette = MarketScreenPalettes.favorites;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: palette.softBg(isDark),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.favorite_border_rounded, size: 44, color: palette.accent),
            ),
            const SizedBox(height: 20),
            Text(
              loc.translate('favorites_empty'),
              style: GoogleFonts.outfit(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('favorites_empty_desc'),
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: AppColors.textSecondary(isDark),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.accent,
                side: BorderSide(color: palette.accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => _importQr(context, favorites, loc, theme),
              icon: const Icon(Icons.qr_code_scanner, size: 18),
              label: Text(
                loc.translate('favorites_import_qr'),
                style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavoriteTile(
    BuildContext context,
    Product product,
    FavoritesProvider favorites,
    CartProvider cart,
    LocalizationProvider loc,
    bool isDark,
  ) {
    final name = loc.isTurkish ? product.turkishName : product.name;
    final category = loc.isTurkish ? product.turkishCategory : product.category;
    final palette = MarketScreenPalettes.favorites;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MarketScreenPalettes.cardBg(isDark),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MarketScreenPalettes.cardBorder(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: MarketScreenPalettes.softInputBg(isDark),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppCachedImage(
              imageUrl: product.imageUrl,
              width: 66,
              height: 66,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: AppColors.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${product.effectivePrice.toStringAsFixed(2).replaceAll('.', ',')} TL',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.textPrimary(isDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              final added = cart.addItem(product);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: added ? palette.accent : AppColors.error,
                  content: Text(
                    added
                        ? '$name ${loc.translate('scan_success')}'
                        : loc.translate('stock_insufficient', params: {'stock': '${product.stockQuantity}'}),
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: palette.softBg(isDark),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.accent.withValues(alpha: 0.5)),
              ),
              child: Icon(Icons.add_rounded, size: 20, color: palette.accent),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: loc.translate('remove_from_favorites'),
            icon: Icon(Icons.favorite_rounded, size: 21, color: palette.accent),
            onPressed: () => favorites.removeBarcode(product.barcode),
          ),
        ],
      ),
    );
  }
}
