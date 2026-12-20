import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/market_screen_palettes.dart';
import '../providers/cart_provider.dart';
import '../providers/shared_cart_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/ai_campaign_provider.dart';
import 'cart/widgets/cart_item_tile.dart';
import 'cart/widgets/cart_summary.dart';
import 'cart/widgets/campaign_tracker_card.dart';
import 'cart/widgets/cart_recommendation_carousel.dart';
import 'store_map_screen.dart';
import 'payment_screen.dart';
import 'cart/widgets/split_bill_dialog.dart';
import 'widgets/group_invite_dialog.dart';
import '../widgets/common/empty_states/empty_cart_view.dart';

class CartScreen extends StatefulWidget {
  final VoidCallback? onOpenScanner;

  const CartScreen({super.key, this.onOpenScanner});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _hasNavigatedToCheckout = false;

  void _showGroupCartDialog(
    BuildContext context, 
    SharedCartProvider sharedCart, 
    CartProvider cart, 
    LocalizationProvider loc, 
    AuthProvider auth
  ) {
    final codeController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          loc.translate('group_shopping'), 
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold)
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                loc.translate('group_shopping_desc'),
                style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal.shade600,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  if (cart.activeStore == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(loc.translate('please_select_store_first'))),
                    );
                    return;
                  }
                  sharedCart.startSharedCart(cart.activeStore!, auth.username ?? 'Müşteri');
                  cart.clearCart();
                },
                child: Text(loc.translate('start_group_shopping')),
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              TextField(
                controller: codeController,
                decoration: InputDecoration(
                  labelText: loc.translate('group_code_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                style: GoogleFonts.outfit(),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  final code = codeController.text.trim();
                  if (code.isEmpty) return;
                  Navigator.pop(ctx);
                  final success = await sharedCart.joinSharedCart(code, auth.username ?? 'Katılımcı');
                  if (success) {
                    cart.clearCart();
                  } else {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(loc.translate('group_not_found'))),
                      );
                    }
                  }
                },
                child: Text(loc.translate('join_group')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(loc.translate('cancel')),
          ),
        ],
      ),
    ).then((_) => codeController.dispose());
  }

  void _showSplitDialog(BuildContext context, SharedCartProvider sharedCart, LocalizationProvider loc) {
    showDialog(
      context: context,
      builder: (context) => SplitBillDialog(sharedCart: sharedCart, localization: loc),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final sharedCart = Provider.of<SharedCartProvider>(context);
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    // Auto-navigate to payment screen if group checkout has been initiated by the creator
    if (sharedCart.isSharedMode && sharedCart.status == 'checking_out' && !_hasNavigatedToCheckout) {
      _hasNavigatedToCheckout = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const PaymentScreen()),
        ).then((_) {
          if (mounted) _hasNavigatedToCheckout = false;
        });
      });
    }

    final hasItems = sharedCart.isSharedMode ? sharedCart.items.isNotEmpty : cart.items.isNotEmpty;
    final activeItems = sharedCart.isSharedMode ? sharedCart.items : cart.items;
    final isDark = themeProvider.isDarkMode;
    final palette = MarketScreenPalettes.cart;

    return Scaffold(
      backgroundColor: MarketScreenPalettes.pageBg(isDark),
      appBar: AppBar(
        title: Text(
          sharedCart.isSharedMode
              ? '${localization.isTurkish ? 'Grup Sepeti' : 'Group Cart'} (${sharedCart.code})'
              : localization.translate('cart'),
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
          if (sharedCart.isSharedMode) ...[
            IconButton(
              icon: Icon(Icons.person_add_alt_1_outlined, color: palette.accent),
              tooltip: localization.translate('shared_list_invite'),
              onPressed: () {
                final code = sharedCart.code;
                if (code == null) return;
                showDialog<void>(
                  context: context,
                  builder: (_) => GroupInviteDialog(
                    code: code,
                    title: localization.translate('shared_list_invite'),
                    inviteText: localization.translate(
                      'shared_list_invite_text',
                      params: {'code': code},
                    ),
                    localization: localization,
                    themeProvider: themeProvider,
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.exit_to_app, color: AppColors.error),
              tooltip: localization.isTurkish ? 'Gruptan Ayrıl' : 'Leave Group',
              onPressed: () => sharedCart.leaveSharedCart(),
            ),
          ] else ...[
            Container(
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: palette.softBg(isDark),
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconButton(
                icon: Icon(Icons.group_add_outlined, color: palette.accent, size: 20),
                tooltip: localization.isTurkish ? 'Grup Alışverişi' : 'Group Shopping',
                onPressed: () => _showGroupCartDialog(context, sharedCart, cart, localization, auth),
              ),
            ),
            if (cart.activeStore != null)
              Container(
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: MarketScreenPalettes.store.softBg(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  icon: Icon(Icons.map_outlined, color: MarketScreenPalettes.store.accent, size: 20),
                  tooltip: localization.isTurkish ? 'Mağaza Haritası' : 'Store Map',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const StoreMapScreen()),
                    );
                  },
                ),
              ),
          ]
        ],
      ),
      body: !hasItems
          ? _buildEmptyCart(context, localization, themeProvider, sharedCart.isSharedMode)
          : Column(
              children: [
                _buildAICampaignSection(context, localization, themeProvider, cart),
                if (sharedCart.isSharedMode)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.groups, color: Colors.amber),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                localization.isTurkish
                                    ? 'Ortak sepet aktif! Kurucu: ${sharedCart.creatorName}'
                                    : 'Shared cart active! Creator: ${sharedCart.creatorName}',
                                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Text(
                                localization.isTurkish
                                    ? 'Gruptaki Kişiler: ${sharedCart.members.map((m) => m['name']).join(', ')}'
                                    : 'Members: ${sharedCart.members.map((m) => m['name']).join(', ')}',
                                style: GoogleFonts.outfit(color: Colors.grey, fontSize: 11),
                              ),
                              if (sharedCart.isLocked)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.lock, size: 12, color: Colors.redAccent),
                                      const SizedBox(width: 4),
                                      Text(
                                        localization.translate('cart_locked_banner'),
                                        style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (sharedCart.isCreator && sharedCart.status == 'active')
                          IconButton(
                            icon: Icon(
                              sharedCart.isLocked ? Icons.lock : Icons.lock_open,
                              color: sharedCart.isLocked ? Colors.redAccent : Colors.amber,
                            ),
                            tooltip: sharedCart.isLocked
                                ? localization.translate('unlock_cart_btn')
                                : localization.translate('lock_cart_btn'),
                            onPressed: () => sharedCart.toggleLock(!sharedCart.isLocked),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: activeItems.length + (sharedCart.isSharedMode ? 0 : 2),
                    itemBuilder: (context, index) {
                      if (index < activeItems.length) {
                        final item = activeItems[index];
                        return CartItemTile(
                          item: item,
                          cart: cart,
                          localization: localization,
                          themeProvider: themeProvider,
                          addedByName: sharedCart.isSharedMode
                              ? sharedCart.addedByNameFor(item.product.id)
                              : null,
                          onAdd: sharedCart.isSharedMode ? () => sharedCart.addItem(item.product, auth.username ?? 'Katılımcı') : null,
                          onDecrement: sharedCart.isSharedMode ? () => sharedCart.decrementItem(item.product) : null,
                          onRemove: sharedCart.isSharedMode ? () => sharedCart.removeItem(item.product) : null,
                        );
                      } else if (index == activeItems.length) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: CampaignTrackerCard(
                            cart: cart,
                            localization: localization,
                            themeProvider: themeProvider,
                          ),
                        );
                      } else {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: CartRecommendationCarousel(
                            cart: cart,
                            localization: localization,
                            themeProvider: themeProvider,
                          ),
                        );
                      }
                    },
                  ),
                ),
                CartSummary(
                  cart: cart,
                  localization: localization,
                  themeProvider: themeProvider,
                  customSubtotal: sharedCart.isSharedMode ? sharedCart.subtotal : null,
                  customSavings: sharedCart.isSharedMode ? sharedCart.totalSavings : null,
                  customTax: sharedCart.isSharedMode ? sharedCart.tax : null,
                  customTotal: sharedCart.isSharedMode ? sharedCart.total : null,
                  onCheckout: () {
                    if (sharedCart.isSharedMode) {
                      if (sharedCart.isCreator) {
                        _showSplitDialog(context, sharedCart, localization);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              localization.isTurkish
                                  ? 'Ödemeyi sadece grup kurucusu başlatabilir. Lütfen bekleyin.'
                                  : 'Only the group creator can start payment. Please wait.',
                            ),
                          ),
                        );
                      }
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const PaymentScreen()),
                      );
                    }
                  },
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyCart(
    BuildContext context,
    LocalizationProvider localization,
    ThemeProvider themeProvider,
    bool isShared,
  ) {
    return EmptyCartView(
      isShared: isShared,
      onOpenScanner: widget.onOpenScanner,
    );
  }

  Widget _buildAICampaignSection(
    BuildContext context,
    LocalizationProvider localization,
    ThemeProvider themeProvider,
    CartProvider cart,
  ) {
    final sharedCart = Provider.of<SharedCartProvider>(context, listen: false);
    if (sharedCart.isSharedMode) return const SizedBox.shrink();

    final aiCampaign = Provider.of<AICampaignProvider>(context);

    if (aiCampaign.isAnalyzing) {
      return Container(
        margin: const EdgeInsets.only(left: 16, right: 16, top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: themeProvider.isDarkMode ? Colors.grey.shade900 : Colors.teal.shade50.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.teal.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                localization.isTurkish
                    ? '🤖 Yapay Zeka alışveriş sepetinizi analiz ediyor...'
                    : '🤖 AI is analyzing your shopping patterns...',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: themeProvider.isDarkMode ? Colors.white70 : Colors.teal.shade900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (aiCampaign.hasSuggestion) {
      final isDark = themeProvider.isDarkMode;
      return Container(
        margin: const EdgeInsets.only(left: 16, right: 16, top: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                : [Colors.teal.shade50, Colors.teal.shade100.withValues(alpha: 0.5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.teal.withValues(alpha: 0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(
                right: -20,
                top: -20,
                child: Icon(
                  Icons.auto_awesome,
                  size: 100,
                  color: Colors.teal.withValues(alpha: 0.06),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            aiCampaign.getSuggestionTitle(localization.isTurkish),
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.close, size: 16, color: Colors.grey),
                          onPressed: () => aiCampaign.dismissSuggestion(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      aiCampaign.getSuggestionDesc(localization.isTurkish),
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: isDark ? Colors.grey.shade400 : Colors.blueGrey.shade700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            aiCampaign.suggestedCouponCode!,
                            style: GoogleFonts.shareTechMono(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.add_shopping_cart, size: 14),
                          label: Text(
                            localization.isTurkish ? 'Kuponu Uygula' : 'Apply Coupon',
                            style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () {
                            final code = aiCampaign.suggestedCouponCode!;
                            final success = cart.applyPromoCode(code);
                            if (success) {
                              aiCampaign.dismissSuggestion();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: Colors.teal,
                                  content: Text(
                                    localization.isTurkish
                                        ? 'Yapay zeka indirim kuponu başarıyla sepetinize uygulandı!'
                                        : 'AI discount coupon successfully applied to your cart!',
                                    style: GoogleFonts.outfit(),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
