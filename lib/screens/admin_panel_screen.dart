import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/coupon.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../services/admin_audit_helper.dart';
import 'admin/tabs/dashboard_tab.dart';
import 'admin/tabs/products_tab.dart';
import 'admin/tabs/transactions_tab.dart';
import 'admin/tabs/coupons_tab.dart';
import 'admin/tabs/refunds_tab.dart';
import 'admin/tabs/backup_tab.dart';
import 'admin/widgets/product_dialog.dart';
import 'admin/widgets/admin_delete_dialog.dart';
import 'receipt_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Receipt> _receipts = [];
  List<Product> _products = [];
  List<Coupon> _coupons = [];
  List<Map<String, dynamic>> _conflicts = [];
  bool _isLoadingData = true;

  double _totalSales = 0.0;
  double _totalProfit = 0.0;
  int _totalTx = 0;
  double _avgTicketSize = 0.0;
  Map<String, double> _paymentBreakdown = {};

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isStaff = auth.role == 'staff';
    _tabController = TabController(length: isStaff ? 2 : 6, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAdminData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAdminData() async {
    setState(() => _isLoadingData = true);
    await DatabaseService.init();
    final receipts = await StorageService.getReceipts();
    final conflicts = await DatabaseService.getStockConflicts();
    
    if (mounted) {
      setState(() {
        _receipts = receipts;
        _products = List.from(DatabaseService.products);
        _coupons = List.from(DatabaseService.coupons);
        _conflicts = conflicts;
        _calculateStats();
        _isLoadingData = false;
      });
    }
  }

  void _calculateStats() {
    _totalSales = 0.0; _totalProfit = 0.0; _totalTx = _receipts.length;
    _paymentBreakdown = {};

    for (var r in _receipts) {
      _totalSales += r.totalAmount;
      double receiptCost = 0.0;
      for (var item in r.items) {
        receiptCost += (item.product.costPrice) * item.quantity;
      }
      _totalProfit += (r.subtotal - r.savings) - receiptCost;
      _paymentBreakdown[r.paymentMethod] = (_paymentBreakdown[r.paymentMethod] ?? 0) + r.totalAmount;
    }
    _avgTicketSize = _totalTx > 0 ? _totalSales / _totalTx : 0.0;
  }

  void _showDeleteConfirmation(Product product) {
    final localization = Provider.of<LocalizationProvider>(context, listen: false);
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    AdminDeleteDialog.show(
      context,
      product: product,
      localization: localization,
      themeProvider: themeProvider,
      onDeleteConfirmed: _loadAdminData,
    );
  }

  void _showReceiptDetailDialog(Receipt receipt) {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 450),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Scaffold(
              backgroundColor: themeProvider.isDarkMode ? const Color(0xFF121212) : Colors.grey.shade50,
              body: ReceiptScreen(receipt: receipt),
            ),
          ),
        ),
      ),
    );
  }
  
  Future<void> _openAuditScanner(BuildContext context) async {
    final localization = Provider.of<LocalizationProvider>(context, listen: false);
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    await AdminAuditHelper.openAuditScanner(
      context: context,
      localization: localization,
      themeProvider: themeProvider,
    );
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isStaff = authProvider.role == 'staff';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.teal.shade500.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.admin_panel_settings, color: Colors.teal),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                localization.translate('admin_title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.blueGrey.shade900),
              ),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: !isStaff,
          indicatorColor: Colors.teal.shade600,
          labelColor: Colors.teal.shade600,
          unselectedLabelColor: Colors.grey,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          tabs: isStaff
              ? [
                  Tab(icon: const Icon(Icons.shopping_bag_outlined), text: localization.translate('products')),
                  Tab(icon: const Icon(Icons.receipt_long_outlined), text: localization.translate('transactions')),
                ]
              : [
                  Tab(icon: const Icon(Icons.dashboard_outlined), text: localization.translate('dashboard')),
                  Tab(icon: const Icon(Icons.shopping_bag_outlined), text: localization.translate('products')),
                  Tab(icon: const Icon(Icons.receipt_long_outlined), text: localization.translate('transactions')),
                  Tab(icon: const Icon(Icons.local_offer_outlined), text: localization.translate('coupons')),
                  Tab(icon: const Icon(Icons.assignment_return_outlined), text: localization.translate('refund_request')),
                  Tab(icon: const Icon(Icons.backup_outlined), text: localization.translate('backup_tab_title')),
                ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
            onPressed: () => _openAuditScanner(context),
            tooltip: localization.translate('scan_basket_audit'),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.teal),
            onSelected: (value) {
              if (value == 'lang') {
                localization.toggleLanguage();
              } else if (value == 'theme') {
                themeProvider.toggleTheme();
              } else if (value == 'logout') {
                authProvider.logout();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'lang',
                child: Row(children: [Icon(Icons.language, color: Colors.teal.shade600, size: 20), const SizedBox(width: 10), Text(localization.locale == 'tr' ? 'English (EN)' : 'Türkçe (TR)', style: GoogleFonts.outfit())]),
              ),
              PopupMenuItem(
                value: 'theme',
                child: Row(children: [Icon(isDark ? Icons.light_mode : Icons.dark_mode, color: isDark ? Colors.amber : Colors.blueGrey.shade700, size: 20), const SizedBox(width: 10), Text(isDark ? localization.translate('light_theme') : localization.translate('dark_theme'), style: GoogleFonts.outfit())]),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(children: [const Icon(Icons.logout, color: Colors.redAccent, size: 20), const SizedBox(width: 10), Text(localization.translate('logout'), style: GoogleFonts.outfit(color: Colors.redAccent, fontWeight: FontWeight.bold))]),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : TabBarView(
              controller: _tabController,
              children: isStaff
                  ? [
                      ProductsTab(products: _products, isDark: isDark, localization: localization, onEditProduct: (p) => showAddEditProductDialog(context, product: p, onSaved: _loadAdminData), onDeleteProduct: null),
                      TransactionsTab(receipts: _receipts, isDark: isDark, localization: localization, onViewReceiptDetail: _showReceiptDetailDialog),
                    ]
                  : [
                      DashboardTab(totalSales: _totalSales, totalProfit: _totalProfit, totalTx: _totalTx, productsCount: _products.length, avgTicketSize: _avgTicketSize, paymentBreakdown: _paymentBreakdown, receipts: _receipts, products: _products, conflicts: _conflicts, isDark: isDark, localization: localization, onViewReceiptDetail: _showReceiptDetailDialog, onViewAllTransactions: () => _tabController.animateTo(2), onRefresh: _loadAdminData),
                      ProductsTab(products: _products, isDark: isDark, localization: localization, onEditProduct: (p) => showAddEditProductDialog(context, product: p, onSaved: _loadAdminData), onDeleteProduct: _showDeleteConfirmation),
                      TransactionsTab(receipts: _receipts, isDark: isDark, localization: localization, onViewReceiptDetail: _showReceiptDetailDialog),
                      CouponsTab(coupons: _coupons, isDark: isDark, localization: localization, onRefresh: _loadAdminData),
                      RefundsTab(isDark: isDark, localization: localization),
                      BackupTab(products: _products, coupons: _coupons, receipts: _receipts, isDark: isDark, localization: localization),
                    ],
            ),
      floatingActionButton: _tabController.index == (isStaff ? 0 : 1)
          ? FloatingActionButton.extended(
              backgroundColor: Colors.teal.shade600,
              onPressed: () => showAddEditProductDialog(context, onSaved: _loadAdminData),
              icon: const Icon(Icons.add, color: Colors.white),
              label: Text(localization.translate('add_product'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white)),
            )
          : null,
    );
  }
}
