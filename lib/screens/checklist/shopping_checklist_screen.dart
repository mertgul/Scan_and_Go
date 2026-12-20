import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import '../../providers/shopping_list_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/ar_navigation_provider.dart';
import '../../providers/shared_list_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/shopping_list_item.dart';
import '../../models/shared_list_item.dart';
import '../../services/database_service.dart';
import '../../services/share_payload_service.dart';
import '../../core/utils/app_haptics.dart';
import '../widgets/store_map_painter.dart';
import '../widgets/share_qr_dialog.dart';
import '../widgets/qr_import_screen.dart';
import '../widgets/group_invite_dialog.dart';
import '../ar/ar_navigation_screen.dart';

class ShoppingChecklistScreen extends StatefulWidget {
  const ShoppingChecklistScreen({super.key});

  @override
  State<ShoppingChecklistScreen> createState() => _ShoppingChecklistScreenState();
}

class _ShoppingChecklistScreenState extends State<ShoppingChecklistScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _activeRouteStopIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Ortak liste modundaysa gerçek zamanlı kalemleri, değilse yerel listeyi
  /// aynı görünüm modeline dönüştürür.
  List<ShoppingListItem> _resolveItems(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
  ) {
    if (!sharedList.isSharedMode) return listProvider.items;

    return sharedList.items
        .map((item) {
          final product = item.product;
          if (product == null) return null;
          return ShoppingListItem(
            id: product.id,
            product: product,
            quantity: item.quantity,
            isChecked: item.isChecked,
          );
        })
        .whereType<ShoppingListItem>()
        .toList();
  }

  int _checkedCount(List<ShoppingListItem> items) =>
      items.where((item) => item.isChecked).length;

  double _estimatedTotal(List<ShoppingListItem> items) => items.fold(
        0.0,
        (sum, item) => sum + (item.product.effectivePrice * item.quantity),
      );

  double _progress(List<ShoppingListItem> items) =>
      items.isEmpty ? 0.0 : _checkedCount(items) / items.length;

  Future<void> _toggleChecked(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    ShoppingListItem item,
  ) async {
    if (sharedList.isSharedMode) {
      await sharedList.toggleChecked(
        item.product.barcode,
        userName: auth.username ?? 'Müşteri',
      );
    } else {
      await listProvider.toggleChecked(item.product.id);
    }
  }

  Future<void> _setQuantity(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    ShoppingListItem item,
    int quantity,
  ) async {
    if (sharedList.isSharedMode) {
      await sharedList.setQuantity(
        item.product.barcode,
        quantity,
        userName: auth.username ?? 'Müşteri',
      );
    } else {
      await listProvider.updateQuantity(item.product.id, quantity);
    }
  }

  Future<void> _removeItem(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    ShoppingListItem item,
  ) async {
    if (sharedList.isSharedMode) {
      await sharedList.removeItem(item.product.barcode);
    } else {
      await listProvider.removeItem(item.product.id);
    }
  }

  void _showAddProductSheet(
    BuildContext context,
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final query = _searchQuery.toLowerCase();
          final available = DatabaseService.products.where((p) {
            final name = (loc.isTurkish ? p.turkishName : p.name).toLowerCase();
            final cat = (loc.isTurkish ? p.turkishCategory : p.category).toLowerCase();
            return name.contains(query) || cat.contains(query);
          }).toList();

          final activeBarcodes = sharedList.isSharedMode
              ? sharedList.items.map((item) => item.barcode).toSet()
              : listProvider.items.map((item) => item.product.barcode).toSet();

          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  loc.isTurkish ? 'Listeye Ürün Ekle' : 'Add Item to List',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (sharedList.isSharedMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      loc.translate('checklist_shared_synced'),
                      style: GoogleFonts.outfit(fontSize: 11.5, color: Colors.teal),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    setSheetState(() => _searchQuery = val);
                  },
                  decoration: InputDecoration(
                    hintText: loc.isTurkish ? 'Ürün adı veya reyon ara...' : 'Search product or aisle...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF1E293B) : Colors.grey.shade100,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: available.length,
                    itemBuilder: (context, idx) {
                      final product = available[idx];
                      final name = loc.isTurkish ? product.turkishName : product.name;
                      final category = loc.isTurkish ? product.turkishCategory : product.category;
                      final isAlreadyInList = activeBarcodes.contains(product.barcode);

                      return ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.shopping_bag_outlined, color: Colors.teal),
                        ),
                        title: Text(name, style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '$category • ${product.effectivePrice.toStringAsFixed(2)} TL',
                          style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isAlreadyInList ? Colors.grey.shade700 : Colors.teal,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          ),
                          onPressed: () async {
                            if (sharedList.isSharedMode) {
                              await sharedList.addProduct(
                                product,
                                userName: auth.username ?? 'Müşteri',
                              );
                            } else {
                              await listProvider.addItem(product);
                            }
                            AppHaptics.buttonTap();
                            setSheetState(() {});
                          },
                          child: Text(
                            isAlreadyInList
                                ? (loc.isTurkish ? 'Eklendi (+1)' : 'Added (+1)')
                                : (loc.isTurkish ? 'Ekle' : 'Add'),
                            style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _buildShareText(
    List<ShoppingListItem> items,
    LocalizationProvider loc,
    String code,
  ) {
    final buffer = StringBuffer()
      ..writeln('🛒 ${loc.translate('list_share_header')}');
    for (final item in items) {
      final name = loc.isTurkish ? item.product.turkishName : item.product.name;
      buffer.writeln(
        '${item.quantity}x $name – ${(item.product.effectivePrice * item.quantity).toStringAsFixed(2)} TL',
      );
    }
    buffer
      ..writeln('${loc.translate('list_share_total')}: ${_estimatedTotal(items).toStringAsFixed(2)} TL')
      ..writeln()
      ..writeln('${loc.translate('list_share_import_label')}: $code');
    return buffer.toString();
  }

  Future<void> _shareListAsText(
    List<ShoppingListItem> items,
    LocalizationProvider loc,
  ) async {
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('no_items_to_share'))),
      );
      return;
    }

    final code = SharePayloadService.encodeShoppingList(
      items.map((item) => SharePayloadItem(
            barcode: item.product.barcode,
            quantity: item.quantity,
          )),
    );
    await Share.share(
      _buildShareText(items, loc, code),
      subject: loc.translate('list_share_header'),
    );
  }

  Future<void> _showListQr(
    List<ShoppingListItem> items,
    LocalizationProvider loc,
    ThemeProvider theme,
  ) async {
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('no_items_to_share'))),
      );
      return;
    }

    final code = SharePayloadService.encodeShoppingList(
      items.map((item) => SharePayloadItem(
            barcode: item.product.barcode,
            quantity: item.quantity,
          )),
    );

    await showDialog<void>(
      context: context,
      builder: (_) => ShareQrDialog(
        title: loc.translate('share_list'),
        subtitle: loc.translate('list_qr_subtitle'),
        payload: code,
        shareText: _buildShareText(items, loc, code),
        localization: loc,
        themeProvider: theme,
      ),
    );
  }

  Future<void> _applyImportedPayload(
    SharePayload? payload,
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
  ) async {
    if (payload == null || payload.type != SharePayloadType.shoppingList) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('list_import_invalid'))),
      );
      return;
    }

    final found = <ShoppingListItem>[];
    var missing = 0;
    for (final item in payload.items) {
      final product = DatabaseService.getProductByBarcode(item.barcode);
      if (product == null) {
        missing++;
        continue;
      }
      found.add(ShoppingListItem(
        id: product.id,
        product: product,
        quantity: item.quantity,
      ));
    }

    if (found.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc.translate('list_import_result', params: {
              'added': '0',
              'missing': '$missing',
            }),
          ),
        ),
      );
      return;
    }

    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.translate('list_import_title')),
        content: Text(loc.translate('list_import_mode_desc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: Text(loc.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'merge'),
            child: Text(loc.translate('list_import_merge')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade600,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, 'replace'),
            child: Text(loc.translate('list_import_replace')),
          ),
        ],
      ),
    );

    if (mode == null || mode == 'cancel') return;

    final replace = mode == 'replace';
    if (sharedList.isSharedMode) {
      if (replace) await sharedList.clearItems();
      for (final item in found) {
        await sharedList.addProduct(
          item.product,
          userName: auth.username ?? 'Müşteri',
          quantity: item.quantity,
        );
      }
    } else {
      if (replace) await listProvider.clearAll();
      for (final item in found) {
        await listProvider.addItem(item.product, quantity: item.quantity);
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.teal.shade700,
        content: Text(
          loc.translate('list_import_result', params: {
            'added': '${found.length}',
            'missing': '$missing',
          }),
        ),
      ),
    );
  }

  Future<void> _importFromClipboard(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
  ) async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboardData?.text?.trim();
    if (text == null || text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('clipboard_empty'))),
      );
      return;
    }

    await _applyImportedPayload(
      SharePayloadService.decode(text),
      listProvider,
      sharedList,
      auth,
      loc,
    );
  }

  Future<void> _importFromQr(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    ThemeProvider theme,
  ) async {
    final raw = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => QrImportScreen(
          title: loc.translate('import_from_qr'),
          hint: loc.translate('qr_scan_hint'),
          localization: loc,
          themeProvider: theme,
        ),
      ),
    );
    if (raw == null || !mounted) return;

    await _applyImportedPayload(
      SharePayloadService.decode(raw),
      listProvider,
      sharedList,
      auth,
      loc,
    );
  }

  void _showShareSheet(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    ThemeProvider theme,
    List<ShoppingListItem> items,
  ) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(loc.translate('share_as_text')),
              onTap: () {
                Navigator.pop(ctx);
                _shareListAsText(items, loc);
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(loc.translate('share_qr_code')),
              onTap: () {
                Navigator.pop(ctx);
                _showListQr(items, loc, theme);
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: Text(loc.translate('import_from_clipboard')),
              onTap: () {
                Navigator.pop(ctx);
                _importFromClipboard(listProvider, sharedList, auth, loc);
              },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(loc.translate('import_from_qr')),
              onTap: () {
                Navigator.pop(ctx);
                _importFromQr(listProvider, sharedList, auth, loc, theme);
              },
            ),
            const Divider(height: 1),
            if (sharedList.isSharedMode)
              ListTile(
                leading: const Icon(Icons.person_add_alt_1),
                title: Text(loc.translate('shared_list_invite')),
                onTap: () {
                  Navigator.pop(ctx);
                  _showInviteDialog(sharedList, loc, theme);
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.group_add_outlined),
                title: Text(loc.translate('start_shared_list')),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSharedListDialog(listProvider, sharedList, auth, loc, items);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showSharedListDialog(
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    List<ShoppingListItem> items,
  ) {
    final codeController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          loc.translate('shared_list'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                loc.translate('shared_list_desc'),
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
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final success = await sharedList.startSharedList(
                    auth.username ?? 'Müşteri',
                    initialItems: items
                        .map((item) => SharedListItem(
                              barcode: item.product.barcode,
                              quantity: item.quantity,
                              isChecked: item.isChecked,
                            ))
                        .toList(),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? loc.translate('shared_list_started')
                            : loc.translate('shared_list_need_login'),
                      ),
                    ),
                  );
                },
                child: Text(loc.translate('start_shared_list')),
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              TextField(
                controller: codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: loc.translate('shared_list_code_label'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                style: GoogleFonts.shareTechMono(),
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
                  final messenger = ScaffoldMessenger.of(context);
                  final code = codeController.text.trim();
                  if (code.isEmpty) return;
                  final success = await sharedList.joinSharedList(
                    code,
                    auth.username ?? 'Katılımcı',
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? loc.translate('shared_list_joined')
                            : loc.translate('shared_list_not_found'),
                      ),
                    ),
                  );
                },
                child: Text(loc.translate('join_shared_list')),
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

  void _showInviteDialog(
    SharedListProvider sharedList,
    LocalizationProvider loc,
    ThemeProvider theme,
  ) {
    final code = sharedList.code;
    if (code == null) return;

    showDialog<void>(
      context: context,
      builder: (_) => GroupInviteDialog(
        code: code,
        title: loc.translate('shared_list_invite'),
        inviteText: loc.translate('shared_list_invite_text', params: {'code': code}),
        localization: loc,
        themeProvider: theme,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listProvider = Provider.of<ShoppingListProvider>(context);
    final sharedList = Provider.of<SharedListProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isDark = theme.isDarkMode;
    final isTr = loc.isTurkish;

    final activeItems = _resolveItems(listProvider, sharedList);

    // Reyon rotasını hesapla
    final routeData = listProvider.calculateOptimizedRoute(
      cart.activeStore,
      isTurkish: isTr,
      items: activeItems,
    );
    final List<Map<String, dynamic>> stops = routeData['stops'] ?? [];
    final List<Point<int>> finalPath = routeData['path'] ?? [];
    final List<List<int>> layout = routeData['layout'] ?? [];
    final Point<int> entry = routeData['entry'] ?? const Point<int>(0, 0);
    final Point<int> exit = routeData['exit'] ?? const Point<int>(9, 0);
    final double estimatedDistance = routeData['estimatedDistanceMeters'] ?? 0.0;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          isTr ? 'Akıllı Reyon Kontrol Listesi' : 'Smart In-Store Checklist',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: loc.translate('share_list'),
            onPressed: () => _showShareSheet(
              listProvider,
              sharedList,
              auth,
              loc,
              theme,
              activeItems,
            ),
          ),
          if (sharedList.isSharedMode)
            IconButton(
              icon: const Icon(Icons.exit_to_app, color: Colors.redAccent),
              tooltip: loc.translate('shared_list_leave'),
              onPressed: () => sharedList.leaveSharedList(),
            ),
          if (activeItems.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: isTr ? 'Listeyi Temizle' : 'Clear List',
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(isTr ? 'Listeyi Temizle?' : 'Clear List?'),
                    content: Text(
                      sharedList.isSharedMode
                          ? loc.translate('clear_shared_list_confirm')
                          : (isTr
                              ? 'Tüm alışveriş listeniz silinecektir.'
                              : 'All list items will be deleted.'),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc.translate('cancel'))),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(isTr ? 'Sil' : 'Delete'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  if (sharedList.isSharedMode) {
                    await sharedList.clearItems();
                  } else {
                    await listProvider.clearAll();
                  }
                }
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.teal,
          labelColor: Colors.teal,
          unselectedLabelColor: isDark ? Colors.grey : Colors.grey.shade600,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(icon: const Icon(Icons.checklist_rtl), text: isTr ? 'Reyon Sıralı Liste' : 'Aisle Sequence'),
            Tab(icon: const Icon(Icons.map_outlined), text: isTr ? 'Canlı Mağaza Haritası' : 'Store Route Map'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(
          isTr ? 'Ürün Ekle' : 'Add Item',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        onPressed: () => _showAddProductSheet(
          context,
          listProvider,
          sharedList,
          auth,
          loc,
          isDark,
        ),
      ),
      body: activeItems.isEmpty
          ? _buildEmptyState(context, listProvider, sharedList, auth, loc, isDark)
          : Column(
              children: [
                if (sharedList.isSharedMode)
                  _buildSharedBanner(sharedList, loc, theme, isDark),
                // 1. Üst İlerleme ve Canlı Bütçe / Rota Özeti
                _buildMetricsHeader(activeItems, estimatedDistance, isDark, isTr, loc),

                // 2. Tab İçerikleri
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // TAB 1: Reyon Sıralı Akıllı Liste
                      _buildAisleSequenceList(
                        activeItems,
                        stops,
                        cart,
                        listProvider,
                        sharedList,
                        auth,
                        loc,
                        isDark,
                        isTr,
                      ),

                      // TAB 2: İnteraktif Harita & Sıradaki Hedef
                      _buildInteractiveMapRoute(
                        layout: layout,
                        path: finalPath,
                        stops: stops,
                        entry: entry,
                        exit: exit,
                        isDark: isDark,
                        isTr: isTr,
                        cart: cart,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSharedBanner(
    SharedListProvider sharedList,
    LocalizationProvider loc,
    ThemeProvider theme,
    bool isDark,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.groups, color: Colors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${loc.translate('shared_list_active')} • ${sharedList.code}',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  '${loc.translate('shared_list_creator')}: ${sharedList.creatorName ?? '-'} • '
                  '${loc.translate('shared_list_members')}: ${sharedList.members.map((m) => m['name']).join(', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 2),
                Text(
                  sharedList.isCompleted
                      ? loc.translate('shared_list_completed')
                      : loc.translate('checklist_shared_synced'),
                  style: GoogleFonts.outfit(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: sharedList.isCompleted ? Colors.orange : Colors.teal,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.person_add_alt_1, color: Colors.teal),
            tooltip: loc.translate('shared_list_invite'),
            onPressed: () => _showInviteDialog(sharedList, loc, theme),
          ),
          if (!sharedList.isCompleted)
            IconButton(
              icon: const Icon(Icons.task_alt, color: Colors.teal),
              tooltip: loc.translate('mark_list_completed'),
              onPressed: () => sharedList.markCompleted(),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    bool isDark,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: Colors.teal.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.format_list_bulleted_add, size: 44, color: Colors.teal),
            ),
            const SizedBox(height: 20),
            Text(
              sharedList.isSharedMode
                  ? loc.translate('shared_list_empty')
                  : (loc.isTurkish ? 'Alışveriş Listeniz Boş' : 'Your Shopping List is Empty'),
              style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              sharedList.isSharedMode
                  ? loc.translate('shared_list_empty_desc')
                  : (loc.isTurkish
                      ? 'Almak istediğiniz ürünleri ekleyin; market içinde reyon sırasına göre en kısa yürüyüş rotasını çıkaralım.'
                      : 'Add items you plan to buy; we will calculate the shortest walking path through the store aisles.'),
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: Colors.grey, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.add),
              label: Text(
                loc.isTurkish ? 'Ürün Eklemeye Başla' : 'Start Adding Items',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
              ),
              onPressed: () => _showAddProductSheet(
                context,
                listProvider,
                sharedList,
                auth,
                loc,
                isDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricsHeader(
    List<ShoppingListItem> items,
    double distance,
    bool isDark,
    bool isTr,
    LocalizationProvider loc,
  ) {
    final checked = _checkedCount(items);
    final total = items.length;
    final progress = _progress(items);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isTr
                    ? 'İlerleme: $checked / $total Ürün'
                    : 'Progress: $checked / $total Items',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              Text(
                '${(progress * 100).toInt()}%',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.teal, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: isDark ? Colors.white12 : Colors.grey.shade200,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.teal),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.directions_walk, size: 16, color: Colors.teal),
                  const SizedBox(width: 4),
                  Text(
                    '~${distance.toStringAsFixed(0)} m ${isTr ? 'yürüyüş' : 'walk'}',
                    style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.payments_outlined, size: 16, color: Colors.amber),
                  const SizedBox(width: 4),
                  Text(
                    '~${_estimatedTotal(items).toStringAsFixed(2)} TL',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.teal),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAisleSequenceList(
    List<ShoppingListItem> items,
    List<Map<String, dynamic>> stops,
    CartProvider cart,
    ShoppingListProvider listProvider,
    SharedListProvider sharedList,
    AuthProvider auth,
    LocalizationProvider loc,
    bool isDark,
    bool isTr,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final item = items[idx];
        final product = item.product;
        final name = isTr ? product.turkishName : product.name;
        final aisle = isTr ? product.turkishCategory : product.category;

        return Dismissible(
          key: Key(product.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) {
            _removeItem(listProvider, sharedList, item);
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: item.isChecked
                    ? Colors.green.withValues(alpha: 0.4)
                    : (isDark ? Colors.white10 : Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                // Checkbox
                InkWell(
                  onTap: () {
                    _toggleChecked(listProvider, sharedList, auth, item);
                    AppHaptics.buttonTap();
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: item.isChecked ? Colors.green : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: item.isChecked ? Colors.green : Colors.grey,
                        width: 1.8,
                      ),
                    ),
                    child: item.isChecked ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
                  ),
                ),
                const SizedBox(width: 12),

                // Ürün Bilgisi
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          decoration: item.isChecked ? TextDecoration.lineThrough : null,
                          color: item.isChecked
                              ? Colors.grey
                              : (isDark ? Colors.white : Colors.black87),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '📍 $aisle',
                              style: GoogleFonts.outfit(fontSize: 11, color: Colors.teal, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(product.effectivePrice * item.quantity).toStringAsFixed(2)} TL',
                            style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      if (sharedList.isSharedMode)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            '${loc.translate('added_by')}: '
                            '${sharedList.findByBarcode(product.barcode)?.updatedByName ?? sharedList.creatorName ?? '-'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(fontSize: 10.5, color: Colors.grey),
                          ),
                        ),
                    ],
                  ),
                ),

                // Adet ve Sepete Ekle Butonu
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      color: Colors.grey,
                      onPressed: () => _setQuantity(
                        listProvider,
                        sharedList,
                        auth,
                        item,
                        item.quantity - 1,
                      ),
                    ),
                    Text('${item.quantity}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      color: Colors.teal,
                      onPressed: () => _setQuantity(
                        listProvider,
                        sharedList,
                        auth,
                        item,
                        item.quantity + 1,
                      ),
                    ),
                    if (!item.isChecked)
                      IconButton(
                        icon: const Icon(Icons.add_shopping_cart, color: Colors.teal, size: 22),
                        tooltip: isTr ? 'Sepete Ekle' : 'Add to Cart',
                        onPressed: () {
                          cart.addProductWithQuantity(product, item.quantity);
                          _toggleChecked(listProvider, sharedList, auth, item);
                          AppHaptics.scanSuccess();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: Colors.teal.shade700,
                              content: Text(isTr ? '$name sepete eklendi!' : 'Added $name to cart!'),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInteractiveMapRoute({
    required List<List<int>> layout,
    required List<Point<int>> path,
    required List<Map<String, dynamic>> stops,
    required Point<int> entry,
    required Point<int> exit,
    required bool isDark,
    required bool isTr,
    required CartProvider cart,
  }) {
    final activeStop = (stops.isNotEmpty && _activeRouteStopIndex < stops.length)
        ? stops[_activeRouteStopIndex]
        : null;

    final Point<int> activeTarget = activeStop != null
        ? (activeStop['point'] as Point<int>)
        : exit;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      child: Column(
        children: [
          // 2D Mağaza Planı Çizimi
          Container(
            height: 280,
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: CustomPaint(
                painter: StoreMapPainter(
                  layout: layout,
                  path: path,
                  stops: stops,
                  entry: entry,
                  exit: exit,
                  isDark: isDark,
                  activeTarget: activeTarget,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Sıradaki Hedef Kartı & AR Kılavuzu Geçişi
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF0F766E).withValues(alpha: 0.3), const Color(0xFF1E293B)]
                    : [const Color(0xFFE6FFFA), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.teal.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isTr ? 'Sıradaki Reyon Hedefi' : 'Next Aisle Target',
                      style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
                    ),
                    if (stops.length > 1)
                      Text(
                        '${_activeRouteStopIndex + 1} / ${stops.length}',
                        style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  activeStop != null
                      ? '${activeStop['category'] ?? "Reyon"} ➔ ${activeStop['label']}'
                      : (isTr ? 'Kasaya ilerleyin ve alışverişi tamamlayın' : 'Proceed to checkout counter'),
                  style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (_activeRouteStopIndex > 0)
                      TextButton.icon(
                        icon: const Icon(Icons.arrow_back, size: 16),
                        label: Text(isTr ? 'Önceki' : 'Previous'),
                        onPressed: () => setState(() => _activeRouteStopIndex--),
                      ),
                    const Spacer(),
                    if (_activeRouteStopIndex < stops.length - 1)
                      TextButton.icon(
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: Text(isTr ? 'Sonraki Durak' : 'Next Stop'),
                        onPressed: () => setState(() => _activeRouteStopIndex++),
                      ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.view_in_ar, size: 18),
                      label: Text(isTr ? 'AR Kılavuzu' : 'AR Guide'),
                      onPressed: () {
                        final arProvider = Provider.of<ArNavigationProvider>(context, listen: false);
                        arProvider.setPath(
                          path,
                          activeStop != null ? activeStop['label'] : 'Çıkış',
                          isTr,
                          layout: layout,
                        );
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const ArNavigationScreen()));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
