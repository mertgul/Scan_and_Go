import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/market_screen_palettes.dart';
import '../models/store.dart';
import '../providers/cart_provider.dart';
import '../providers/theme_provider.dart';
import '../services/database_service.dart';
import '../services/geofence_service.dart';
import 'widgets/store_selection_list_view.dart';
import 'widgets/store_selection_map_view.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/common/skeletons/store_card_skeleton.dart';

class StoreSelectionScreen extends StatefulWidget {
  const StoreSelectionScreen({super.key});

  @override
  State<StoreSelectionScreen> createState() => _StoreSelectionScreenState();
}

class _StoreSelectionScreenState extends State<StoreSelectionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Store> _stores = [];
  Position? _currentPosition;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadStoresAndLocation();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openExternalMap(Store store) async {
    final url = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${store.latitude},${store.longitude}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Harita uygulaması açılamadı.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _loadStoresAndLocation() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final fetchedStores = await DatabaseService.getStores();
      final pos = await GeofenceService.getCurrentLocation();
      if (!mounted) return;

      setState(() {
        _stores = fetchedStores;
        _currentPosition = pos;
        _isLoading = false;
      });

      if (pos != null) {
        _stores.sort((a, b) {
          final distA = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            a.latitude,
            a.longitude,
          );
          final distB = Geolocator.distanceBetween(
            pos.latitude,
            pos.longitude,
            b.latitude,
            b.longitude,
          );
          return distA.compareTo(distB);
        });

        GeofenceService.checkAndTriggerGeofenceNotifications(pos, _stores);
      }
    } catch (e) {
      debugPrint('Error loading stores/location: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _enterStore(Store store) async {
    double distance = 0.0;
    if (_currentPosition != null) {
      distance = GeofenceService.getDistanceToStore(_currentPosition!, store);
    }

    GeofenceService.simulateGeofenceEntry(store);

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await Provider.of<CartProvider>(context, listen: false)
        .setActiveStore(store, isCatalogMode: false);
    if (!mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _currentPosition != null
              ? '${store.name} şubesine giriş yapıldı (Uzaklık: ${distance.toStringAsFixed(0)}m - Test Alışveriş Modu Aktif)'
              : '${store.name} şubesine giriş yapıldı (Test Alışveriş Modu Aktif)',
        ),
        backgroundColor: MarketScreenPalettes.store.accent,
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final palette = MarketScreenPalettes.store;

    return Scaffold(
      backgroundColor: MarketScreenPalettes.pageBg(isDark),
      appBar: AppBar(
        title: Text(
          'Market Şubesi Seçin',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 19,
            color: AppColors.textPrimary(isDark),
          ),
        ),
        backgroundColor: MarketScreenPalettes.cardBg(isDark),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary(isDark)),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: palette.accent),
            onPressed: _loadStoresAndLocation,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: palette.accent,
          indicatorWeight: 3,
          labelColor: palette.accent,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          unselectedLabelColor: AppColors.textSecondary(isDark),
          tabs: const [
            Tab(icon: Icon(Icons.list_rounded), text: 'Şube Listesi'),
            Tab(icon: Icon(Icons.map_outlined), text: 'Haritada Gör'),
          ],
        ),
      ),
      body: _isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 4,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) => const StoreCardSkeleton(),
            )
          : TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                StoreSelectionListView(
                  stores: _stores,
                  currentPosition: _currentPosition,
                  onEnterStore: _enterStore,
                  onOpenExternalMap: _openExternalMap,
                ),
                StoreSelectionMapView(
                  stores: _stores,
                  currentPosition: _currentPosition,
                  onEnterStore: _enterStore,
                  onOpenExternalMap: _openExternalMap,
                ),
              ],
            ),
    );
  }
}
