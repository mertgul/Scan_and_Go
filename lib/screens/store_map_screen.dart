import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/cart_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/ar_navigation_provider.dart';
import '../models/product.dart';
import '../utils/pathfinder.dart';
import 'ar/ar_navigation_screen.dart';
import 'widgets/store_map_painter.dart';

class StoreMapScreen extends StatefulWidget {
  final Product? targetProduct;
  const StoreMapScreen({super.key, this.targetProduct});

  @override
  State<StoreMapScreen> createState() => _StoreMapScreenState();
}

class _StoreMapScreenState extends State<StoreMapScreen> {
  int _activeStepIndex = 0;
  List<List<int>> _layout = [];
  List<Point<int>> _finalPath = [];
  List<Map<String, dynamic>> _orderedStops = [];
  List<Map<String, dynamic>> _steps = [];
  Point<int> _entry = const Point<int>(0, 0);
  Point<int> _exit = const Point<int>(0, 0);
  String? _lastCacheKey;

  void _calculateRouteIfNeeded(CartProvider cart, LocalizationProvider loc) {
    final cacheKey = '${cart.activeStore?.id}_${cart.items.length}_${widget.targetProduct?.id}_${loc.isTurkish}';
    if (_lastCacheKey == cacheKey) return;
    _lastCacheKey = cacheKey;

    final store = cart.activeStore;
    _layout = store?.mapLayout ?? Pathfinder.getDefaultLayout();
    final height = _layout.length;
    final width = _layout[0].length;

    _entry = const Point<int>(0, 0);
    _exit = Point<int>(width - 1, 0);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (_layout[y][x] == Pathfinder.entryGate) {
          _entry = Point<int>(x, y);
        } else if (_layout[y][x] == Pathfinder.exitGate) {
          _exit = Point<int>(x, y);
        }
      }
    }

    final List<Map<String, dynamic>> itemsToVisit = [];
    final Map<Point<int>, List<Product>> pointToProducts = {};

    if (widget.targetProduct != null) {
      final p = widget.targetProduct!;
      if (p.aisleX != null && p.aisleY != null) {
        final pt = Point<int>(p.aisleX!, p.aisleY!);
        pointToProducts.putIfAbsent(pt, () => []).add(p);
      }
    } else {
      for (var item in cart.items) {
        if (item.product.aisleX != null && item.product.aisleY != null) {
          final pt = Point<int>(item.product.aisleX!, item.product.aisleY!);
          pointToProducts.putIfAbsent(pt, () => []).add(item.product);
        }
      }
    }

    pointToProducts.forEach((pt, products) {
      final label = products.map((p) => loc.isTurkish ? p.turkishName : p.name).join(', ');
      itemsToVisit.add({'point': pt, 'label': label, 'products': products});
    });

    final routeData = Pathfinder.optimizeRoute(grid: _layout, entry: _entry, exit: _exit, itemsToVisit: itemsToVisit);
    _finalPath = routeData['path'];
    _orderedStops = List<Map<String, dynamic>>.from(routeData['stops']);

    _steps = [];
    _steps.add({
      'type': 'entry',
      'title': loc.isTurkish ? 'Başlangıç: Giriş Kapısı' : 'Start: Entry Gate',
      'subtitle': loc.isTurkish ? 'Alışverişe başlamak için girişten girin.' : 'Enter from the gate to start.',
      'point': _entry,
    });

    for (int i = 0; i < _orderedStops.length; i++) {
      _steps.add({
        'type': 'stop',
        'title': '${loc.isTurkish ? 'Durak' : 'Stop'} ${i + 1}: ${_orderedStops[i]['label']}',
        'subtitle': loc.isTurkish ? 'Reyon konumundaki ürünü sepetinize ekleyin.' : 'Add the product at the aisle location to your cart.',
        'point': _orderedStops[i]['point'],
      });
    }

    _steps.add({
      'type': 'exit',
      'title': loc.isTurkish ? 'Bitiş: Çıkış Turnikesi' : 'Finish: Exit Checkout',
      'subtitle': loc.isTurkish ? 'Ödeme yapmak için kasaya ilerleyin.' : 'Proceed to checkout counter to pay.',
      'point': _exit,
    });

    if (_activeStepIndex >= _steps.length) _activeStepIndex = _steps.length - 1;
    if (_activeStepIndex < 0) _activeStepIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final isDark = theme.isDarkMode;

    _calculateRouteIfNeeded(cart, loc);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.grey.shade50,
      appBar: AppBar(
        title: Text(loc.isTurkish ? 'Akıllı Mağaza Rotalama' : 'Smart Store Routing', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam_outlined, color: Colors.teal),
            tooltip: loc.isTurkish ? 'AR Rota Kılavuzu' : 'AR Navigation',
            onPressed: () {
              final arProvider = Provider.of<ArNavigationProvider>(context, listen: false);
              String targetLabel = "";
              if (_activeStepIndex < _steps.length) {
                targetLabel = _steps[_activeStepIndex]['title'] ?? "";
              }
              Product? resolvedProduct = widget.targetProduct;
              if (resolvedProduct == null && _orderedStops.isNotEmpty) {
                final prods = _orderedStops.first['products'];
                if (prods is List<Product> && prods.isNotEmpty) {
                  resolvedProduct = prods.first;
                }
              }
              arProvider.setPath(
                _finalPath,
                targetLabel,
                loc.isTurkish,
                layout: _layout,
                targetProduct: resolvedProduct,
              );
              Navigator.push(context, MaterialPageRoute(builder: (context) => const ArNavigationScreen()));
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200, width: 1.5),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: InteractiveViewer(
                  maxScale: 4.0,
                  minScale: 0.5,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return CustomPaint(
                          size: Size(constraints.maxWidth, constraints.maxHeight),
                          painter: StoreMapPainter(
                            layout: _layout,
                            path: _finalPath,
                            stops: _orderedStops,
                            entry: _entry,
                            exit: _exit,
                            isDark: isDark,
                            activeTarget: _steps[_activeStepIndex]['point'],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(32), topRight: Radius.circular(32)),
                border: Border(top: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200, width: 1.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc.isTurkish ? 'Yol Tarifi Talimatları' : 'Routing Directions', style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.teal.shade500.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                        child: Text('${_activeStepIndex + 1} / ${_steps.length}', style: GoogleFonts.shareTechMono(color: Colors.teal, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : Colors.teal.shade50.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.teal.shade100.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: _getStepColor(_steps[_activeStepIndex]['type']).withValues(alpha: 0.15), shape: BoxShape.circle),
                            child: Icon(_getStepIcon(_steps[_activeStepIndex]['type']), color: _getStepColor(_steps[_activeStepIndex]['type']), size: 28),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(_steps[_activeStepIndex]['title'], style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text(_steps[_activeStepIndex]['subtitle'], style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(side: BorderSide(color: isDark ? Colors.grey.shade700 : Colors.grey.shade300), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: _activeStepIndex > 0 ? () => setState(() => _activeStepIndex--) : null,
                          child: Text(loc.isTurkish ? 'Geri' : 'Back', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade600, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(vertical: 14), elevation: 0),
                          onPressed: _activeStepIndex < _steps.length - 1 ? () => setState(() => _activeStepIndex++) : null,
                          child: Text(loc.isTurkish ? 'İleri' : 'Next', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getStepIcon(String type) {
    if (type == 'entry') return Icons.login;
    if (type == 'exit') return Icons.logout;
    return Icons.shopping_basket;
  }

  Color _getStepColor(String type) {
    if (type == 'entry') return Colors.blue;
    if (type == 'exit') return Colors.green;
    return Colors.amber.shade700;
  }
}
