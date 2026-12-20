import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../providers/cart_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/theme_provider.dart';
import '../services/database_service.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../models/store.dart';
import 'scanner/widgets/scanner_overlay.dart';
import 'scanner/widgets/manual_entry_panel.dart';
import 'scanner/widgets/object_detection_dialog.dart';
import 'scanner/widgets/laser_scanner_line.dart';
import 'scanner/widgets/batch_review_panel.dart';
import 'scanner/widgets/scanner_lock_overlay.dart';
import '../providers/shared_cart_provider.dart';
import '../providers/shared_list_provider.dart';
import '../providers/shopping_list_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/auth_provider.dart';
import '../services/share_payload_service.dart';
import '../core/utils/app_haptics.dart';
import '../widgets/animations/flying_cart_overlay.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with SingleTickerProviderStateMixin {
  late AnimationController _laserController;
  late Animation<double> _laserAnimation;
  bool _isCameraActive = true;
  double _zoomScale = 1.0;
  final MobileScannerController _cameraController = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);

  bool _isBatchMode = false;
  final List<CartItem> _batchItems = [];

  // Akıllı Mükerrer (Yinelenen) Tarama Koruması
  String? _lastScannedBarcode;
  DateTime? _lastScannedTime;
  Product? _lastScannedProduct;
  bool _showDuplicateWarning = false;
  String _duplicateWarningMessage = '';
  Timer? _duplicateWarningDismissTimer;

  static const int _sameBarcodeCooldownMs = 3500; // Aynı barkod için 3.5 saniye kilit
  static const int _differentBarcodeCooldownMs = 350; // Farklı ürün için 350ms anlık akış

  // Kamera Güç Tasarrufu ve Otomatik Uyku (Auto-Sleep / Power Saving)
  Timer? _inactivitySleepTimer;
  bool _isPowerSavingSleep = false;
  static const int _sleepTimeoutSeconds = 45;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(duration: const Duration(seconds: 2), vsync: this)..repeat(reverse: true);
    _laserAnimation = Tween<double>(begin: 0.05, end: 0.95).animate(_laserController);
    _resetInactivityTimer();
  }

  void _resetInactivityTimer() {
    _inactivitySleepTimer?.cancel();
    _inactivitySleepTimer = Timer(const Duration(seconds: _sleepTimeoutSeconds), () {
      if (mounted && _isCameraActive && !_isPowerSavingSleep) {
        setState(() {
          _isPowerSavingSleep = true;
        });
        _cameraController.pause();
      }
    });
  }

  void _wakeCamera() {
    if (_isPowerSavingSleep) {
      setState(() {
        _isPowerSavingSleep = false;
      });
      _cameraController.start();
    }
    _resetInactivityTimer();
  }

  @override
  void dispose() {
    _inactivitySleepTimer?.cancel();
    _duplicateWarningDismissTimer?.cancel();
    _laserController.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  void _onBarcodeDetected(
      String barcode, 
      LocalizationProvider localization, 
      CartProvider cart, 
      SharedCartProvider sharedCart, 
      AuthProvider auth) async {
    final now = DateTime.now();

    // Paylaşım kodları (SGL1. / SGF1. / SGGRP1.) barkod olarak okunursa
    // normal ürün aramasına düşmeden ilgili içe aktarma akışına yönlendir.
    final sharePayload = SharePayloadService.decode(barcode);
    if (sharePayload != null) {
      await _handleSharePayload(sharePayload, localization, sharedCart, auth);
      return;
    }

    // 1. Akıllı Mükerrer / Yinelenen Tarama Koruması (Anti-Duplicate Guard)
    if (_lastScannedBarcode == barcode) {
      final elapsed = _lastScannedTime != null
          ? now.difference(_lastScannedTime!).inMilliseconds
          : 0;

      // Aynı barkod 3.5 saniye içinde tekrar gelirse eklemeyi durdur!
      if (elapsed < _sameBarcodeCooldownMs) {
        _triggerDuplicateSuppressionNotice(barcode, localization);
        return;
      }
    } else {
      // Farklı bir ürün okutulduğunda seri akış için sadece 350 ms ara yeterlidir
      if (_lastScannedTime != null && now.difference(_lastScannedTime!).inMilliseconds < _differentBarcodeCooldownMs) {
        return;
      }
    }

    final globalProduct = DatabaseService.getProductByBarcode(barcode);
    _resetInactivityTimer();
    if (globalProduct != null && cart.isProductInStore(globalProduct)) {
      final product = cart.getStoreProduct(globalProduct);

      // Başarılı tarama kaydı
      _lastScannedBarcode = barcode;
      _lastScannedTime = now;
      _lastScannedProduct = product;
      if (_showDuplicateWarning) {
        _duplicateWarningDismissTimer?.cancel();
        setState(() => _showDuplicateWarning = false);
      }

      if (_isBatchMode) {
        final index = _batchItems.indexWhere((item) => item.product.id == product.id);
        final currentQty = index >= 0 ? _batchItems[index].quantity : 0;
        
        if (currentQty + 1 > product.stockQuantity) {
          _showErrorSnackbar(localization.translate('stock_insufficient', params: {'stock': product.stockQuantity.toString()}));
          return;
        }

        setState(() {
          if (index >= 0) {
            _batchItems[index].quantity++;
          } else {
            _batchItems.add(CartItem(product: product, quantity: 1));
          }
        });

        AppHaptics.scanForProductType(
          isWeighted: product.isWeighted,
          isRestricted: product.requiresAgeCheck || product.hasSecurityTag,
        );
        if (mounted) {
          FlyingCartOverlay.show(context);
        }
        _showSuccessSnackbar(localization.isTurkish
            ? '${product.turkishName} eklendi (Seri Toplamı: ${index >= 0 ? _batchItems[index].quantity : 1})'
            : '${product.name} added (Batch Total: ${index >= 0 ? _batchItems[index].quantity : 1})');
        return;
      }
      
      if (product.requiresAgeCheck || product.hasSecurityTag) {
        AppHaptics.warning();
        await _cameraController.stop();
        if (!mounted) return;
        final bool confirm = await _showSecurityWarning(product, localization);
        await _cameraController.start();
        if (!confirm) return;
      }
      
      if (!mounted) return;
      if (sharedCart.isSharedMode) {
        if (sharedCart.isLocked) {
          AppHaptics.warning();
          _showErrorSnackbar(localization.translate('cart_locked_banner'));
          return;
        }
        await sharedCart.addItem(globalProduct, auth.username ?? 'Müşteri');
        AppHaptics.scanForProductType(
          isWeighted: product.isWeighted,
          isRestricted: product.requiresAgeCheck || product.hasSecurityTag,
        );
        if (mounted) {
          FlyingCartOverlay.show(context);
        }
        _showCartUpdateSnackbar(true, product, localization);
      } else {
        final added = cart.addItem(globalProduct);
        if (added) {
          AppHaptics.scanForProductType(
            isWeighted: product.isWeighted,
            isRestricted: product.requiresAgeCheck || product.hasSecurityTag,
          );
          if (mounted) {
            FlyingCartOverlay.show(context);
          }
        } else {
          AppHaptics.warning();
        }
        _showCartUpdateSnackbar(added, product, localization);
      }
    } else {
      AppHaptics.warning();
      _showErrorSnackbar('${localization.translate('not_found')} ($barcode)');
    }
  }

  /// QR ile paylaşılan liste / favori / grup daveti kodlarını işler.
  Future<void> _handleSharePayload(
    SharePayload payload,
    LocalizationProvider localization,
    SharedCartProvider sharedCart,
    AuthProvider auth,
  ) async {
    if (payload.type == SharePayloadType.groupInvite) {
      final code = payload.groupCode;
      if (code == null) return;

      final success = await sharedCart.joinSharedCart(
        code,
        auth.username ?? (localization.isTurkish ? 'Müşteri' : 'Customer'),
      );
      if (!mounted) return;
      if (success) {
        _showSuccessSnackbar(localization.translate('shared_list_joined'));
      } else {
        _showErrorSnackbar(localization.translate('group_not_found'));
      }
      return;
    }

    final isFavorites = payload.type == SharePayloadType.favorites;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isFavorites
              ? localization.translate('favorites_import_qr')
              : localization.translate('list_import_title'),
        ),
        content: Text(
          isFavorites
              ? localization.translate('favorites_qr_subtitle')
              : localization.translate('list_import_mode_desc'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(localization.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade600,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(localization.translate('import_from_qr')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    if (isFavorites) {
      final favorites = Provider.of<FavoritesProvider>(context, listen: false);
      final added = await favorites.importBarcodes(
        payload.items.map((item) => item.barcode),
      );
      if (!mounted) return;
      _showSuccessSnackbar(
        localization.translate('favorites_added', params: {'count': '$added'}),
      );
      return;
    }

    final listProvider = Provider.of<ShoppingListProvider>(context, listen: false);
    final sharedList = Provider.of<SharedListProvider>(context, listen: false);
    final userName = auth.username ?? (localization.isTurkish ? 'Müşteri' : 'Customer');
    var added = 0;
    var missing = 0;

    for (final item in payload.items) {
      final product = DatabaseService.getProductByBarcode(item.barcode);
      if (product == null) {
        missing++;
        continue;
      }
      if (sharedList.isSharedMode) {
        await sharedList.addProduct(product, userName: userName, quantity: item.quantity);
      } else {
        await listProvider.addItem(product, quantity: item.quantity);
      }
      added++;
    }

    if (!mounted) return;
    _showSuccessSnackbar(
      localization.translate('list_import_result', params: {
        'added': '$added',
        'missing': '$missing',
      }),
    );
  }

  void _triggerDuplicateSuppressionNotice(String barcode, LocalizationProvider localization) {    if (_showDuplicateWarning) return;

    // Hafif dokunma bildirimi (Hata değil, bilgilendirici seçim)
    AppHaptics.selection();

    final globalProduct = DatabaseService.getProductByBarcode(barcode);
    final productName = globalProduct != null
        ? (localization.isTurkish ? globalProduct.turkishName : globalProduct.name)
        : barcode;

    setState(() {
      _showDuplicateWarning = true;
      _duplicateWarningMessage = localization.isTurkish
          ? '$productName zaten okundu. Farklı ürün okutun veya adedi artırın.'
          : '$productName already scanned. Scan next item or increment.';
    });

    _duplicateWarningDismissTimer?.cancel();
    _duplicateWarningDismissTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _showDuplicateWarning = false);
      }
    });
  }

  void _forceIncrementLastScannedProduct(
      LocalizationProvider localization, 
      CartProvider cart, 
      SharedCartProvider sharedCart, 
      AuthProvider auth) {
    if (_lastScannedProduct == null) return;
    final product = _lastScannedProduct!;
    
    if (_isBatchMode) {
      final index = _batchItems.indexWhere((item) => item.product.id == product.id);
      if (index >= 0) {
        if (_batchItems[index].quantity + 1 > product.stockQuantity) {
          _showErrorSnackbar(localization.translate('stock_insufficient', params: {'stock': product.stockQuantity.toString()}));
          return;
        }
        setState(() {
          _batchItems[index].quantity++;
          _showDuplicateWarning = false;
        });
        AppHaptics.scanSuccess();
        if (mounted) {
          FlyingCartOverlay.show(context);
        }
        _showSuccessSnackbar(localization.isTurkish
            ? '${product.turkishName} adedi artırıldı (${_batchItems[index].quantity} Adet)'
            : '${product.name} incremented (${_batchItems[index].quantity} Units)');
      }
    } else {
      final added = cart.addItem(product);
      if (added) {
        AppHaptics.scanSuccess();
        if (mounted) {
          FlyingCartOverlay.show(context);
        }
        _showSuccessSnackbar(localization.isTurkish
            ? '${product.turkishName} sepete ilave edildi'
            : 'Added one more ${product.name}');
      }
      setState(() => _showDuplicateWarning = false);
    }
  }

  void _showErrorSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.redAccent,
        content: Text(message, style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _showSuccessSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F766E),
        content: Text(message, style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        duration: const Duration(milliseconds: 1000),
      ),
    );
  }

  void _showCartUpdateSnackbar(bool added, dynamic product, LocalizationProvider localization) {
    if (!mounted) return;
    final announcement = added
        ? '${localization.isTurkish ? product.turkishName : product.name} (${product.price.toStringAsFixed(2)} TL) ${localization.translate('scan_success')}'
        : localization.translate('stock_insufficient', params: {'stock': product.stockQuantity.toString()});

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: added ? const Color(0xFF0F766E) : Colors.redAccent,
        content: Row(
          children: [
            Icon(added ? Icons.check_circle : Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                announcement,
                style: GoogleFonts.outfit(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<bool> _showSecurityWarning(dynamic product, LocalizationProvider localization) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.security, color: Colors.orange), 
            const SizedBox(width: 8), 
            Expanded(
              child: Text(
                localization.translate('security_age_warning'), 
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            localization.translate('security_age_msg'),
            style: GoogleFonts.outfit(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false), 
            child: Text(localization.translate('cancel'), style: GoogleFonts.outfit(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal, 
              foregroundColor: Colors.white, 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(localization.translate('apply'), style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    ) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final localization = Provider.of<LocalizationProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final sharedCart = Provider.of<SharedCartProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    context.select<CartProvider, Store?>((c) => c.activeStore);
    context.select<CartProvider, bool>((c) => c.isCatalogMode);

    if (cart.activeStore == null && !sharedCart.isSharedMode) {
      return ScannerLockOverlay(localization: localization, themeProvider: themeProvider, cart: cart, isStoreNull: true);
    }
    if (cart.isCatalogMode && !sharedCart.isSharedMode) {
      return ScannerLockOverlay(localization: localization, themeProvider: themeProvider, cart: cart, isStoreNull: false);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          sharedCart.isSharedMode
              ? '${localization.translate('scan')} (Grup: ${sharedCart.code})'
              : '${localization.translate('scan')} (${cart.activeStore?.name})',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          Semantics(
            label: localization.isTurkish
                ? (_isBatchMode ? 'Seri tarama açık. Tekli moda geçmek için tıklayın.' : 'Tekli tarama açık. Seri moda geçmek için tıklayın.')
                : (_isBatchMode ? 'Continuous scan active. Tap for single scan.' : 'Single scan active. Tap for continuous scan.'),
            button: true,
            child: IconButton(
              icon: Icon(
                _isBatchMode ? Icons.bolt : Icons.bolt_outlined, 
                color: _isBatchMode ? Colors.amberAccent : Colors.white,
                size: 26,
              ),
              onPressed: () {
                setState(() {
                  _isBatchMode = !_isBatchMode;
                  _batchItems.clear();
                  _showDuplicateWarning = false;
                });
                _showSuccessSnackbar(localization.isTurkish
                    ? (_isBatchMode ? '⚡ Seri Tarama Modu Aktif (Mükerrer Korumalı)' : 'Tekli Tarama Modu Aktif')
                    : (_isBatchMode ? '⚡ Continuous Scan Mode Active' : 'Single Scan Mode Active'));
              },
              tooltip: localization.isTurkish ? 'Seri Tarama Modu (Aç/Kapat)' : 'Toggle Continuous Scan',
            ),
          ),
          Semantics(
            label: localization.isTurkish
                ? (_isCameraActive ? 'Kamerayı kapat' : 'Kamerayı aç')
                : (_isCameraActive ? 'Turn off camera' : 'Turn on camera'),
            button: true,
            child: IconButton(
              icon: Icon(_isCameraActive ? Icons.videocam : Icons.videocam_off, color: Colors.white),
              onPressed: () => setState(() => _isCameraActive = !_isCameraActive),
              tooltip: localization.isTurkish ? 'Kamera Aç/Kapat' : 'Toggle Camera',
            ),
          ),
          Semantics(
            label: localization.isTurkish ? 'Kamera yakınlaştırma (Zoom 1x/2x)' : 'Camera zoom (1x/2x)',
            button: true,
            child: IconButton(
              icon: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _zoomScale > 1.0 ? Colors.amber.shade700 : Colors.black45,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _zoomScale > 1.0 ? Colors.amberAccent : Colors.white60),
                ),
                child: Text(
                  '${_zoomScale.toInt()}x',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              onPressed: () {
                setState(() {
                  _zoomScale = _zoomScale == 1.0 ? 2.0 : 1.0;
                });
                _cameraController.setZoomScale(_zoomScale);
              },
              tooltip: localization.isTurkish ? 'Yakınlaştırma (1x/2x)' : 'Zoom (1x/2x)',
            ),
          ),
          Semantics(
            label: localization.isTurkish ? 'Flaş ışığını aç veya kapat' : 'Toggle flash light',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.flash_on, color: Colors.white), 
              onPressed: () => _cameraController.toggleTorch(),
              tooltip: localization.isTurkish ? 'Flaş' : 'Flash',
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cutOutSize = constraints.maxWidth * 0.7;
                final scanWindow = Rect.fromCenter(
                  center: Offset(constraints.maxWidth / 2, constraints.maxHeight / 2),
                  width: cutOutSize,
                  height: cutOutSize,
                );

                return Stack(
                  children: [
                    if (_isCameraActive)
                      MobileScanner(
                        controller: _cameraController,
                        scanWindow: scanWindow,
                        onDetect: (capture) {
                          final barcodes = capture.barcodes;
                          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                            _onBarcodeDetected(barcodes.first.rawValue!, localization, cart, sharedCart, authProvider);
                          }
                        },
                        errorBuilder: (context, error, child) => Container(
                          color: Colors.grey.shade900,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.camera_alt_outlined, size: 60, color: Colors.grey),
                              const SizedBox(height: 12),
                              Text(localization.translate('camera_error_sim'), style: GoogleFonts.outfit(color: Colors.grey, fontSize: 14)),
                            ],
                          ),
                        ),
                      )
                    else
                      Container(
                        color: Colors.grey.shade900,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.videocam_off, size: 60, color: Colors.grey),
                            const SizedBox(height: 12),
                            Text(localization.translate('camera_disabled'), style: GoogleFonts.outfit(color: Colors.grey, fontSize: 16)),
                          ],
                        ),
                      ),
                Positioned.fill(
                  child: Semantics(
                    label: localization.isTurkish
                        ? 'Kamera barkod vizörü. Ürün barkodunu veya QR kodunu bu çerçeve içine hizalayın.'
                        : 'Camera barcode viewfinder. Align product barcode or QR code inside this frame.',
                    container: true,
                    child: Container(
                      decoration: ShapeDecoration(
                        shape: QrScannerOverlayShape(
                          borderColor: _isBatchMode ? Colors.amberAccent : Colors.teal, 
                          borderRadius: 20, 
                          borderLength: 30, 
                          borderWidth: 8, 
                          cutOutSize: MediaQuery.of(context).size.width * 0.7,
                        ),
                      ),
                    ),
                  ),
                ),
                LaserScannerLine(laserAnimation: _laserAnimation),

                // 0. Otomatik Uyku / Güç Tasarrufu Katmanı (Auto-Sleep Overlay)
                if (_isPowerSavingSleep)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _wakeCamera,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.88),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.teal.shade900.withValues(alpha: 0.4),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.teal.shade400, width: 2),
                                ),
                                child: const Icon(Icons.eco, size: 52, color: Colors.tealAccent),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                localization.isTurkish ? 'Pil & Güç Tasarrufu Modu' : 'Power Saving Mode',
                                style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                localization.isTurkish
                                    ? 'Kamera uyku moduna alındı.\nUyanmak için ekrana dokunun.'
                                    : 'Camera is in sleep mode.\nTap anywhere to wake up.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(color: Colors.grey.shade400, fontSize: 13),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal.shade600,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                ),
                                onPressed: _wakeCamera,
                                icon: const Icon(Icons.touch_app),
                                label: Text(
                                  localization.isTurkish ? 'Taramaya Devam Et' : 'Resume Scanning',
                                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // 1. Üst Mod Bilgilendirme Rozeti
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isBatchMode
                            ? Colors.amber.shade900.withValues(alpha: 0.85)
                            : Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isBatchMode ? Colors.amberAccent : Colors.teal.withValues(alpha: 0.5),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isBatchMode ? Icons.bolt : Icons.qr_code_scanner,
                            color: _isBatchMode ? Colors.amberAccent : Colors.tealAccent,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isBatchMode
                                ? (localization.isTurkish
                                    ? 'SERİ MOD (${_batchItems.fold(0, (sum, i) => sum + i.quantity)} Ürün) • Mükerrer Korumalı'
                                    : 'CONTINUOUS (${_batchItems.fold(0, (sum, i) => sum + i.quantity)} Items) • Protected')
                                : (localization.isTurkish ? 'TEKLİ TARAMA MODU' : 'SINGLE SCAN MODE'),
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 2. Mükerrer / Yinelenen Ürün Uyarı Bildirimi (Aynı ürün tutulduğunda)
                if (_showDuplicateWarning)
                  Positioned(
                    top: 54,
                    left: 20,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.95), // Amber
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4)),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, color: Colors.white, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _duplicateWarningMessage,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => _forceIncrementLastScannedProduct(localization, cart, sharedCart, authProvider),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                localization.isTurkish ? '+1 Ekle' : '+1 Add',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Alt Yapay Zeka & Lazer Bilgilendirme
                Positioned(
                  bottom: 24,
                  left: 16,
                  right: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: localization.isTurkish
                            ? 'Barkodsuz ürünler için Yapay Zeka nesne tanıma kamerasını aç'
                            : 'Open AI object detection camera for barcodeless items',
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            elevation: 6,
                          ),
                          icon: const Icon(Icons.auto_awesome, size: 20),
                          label: Text(
                            localization.translate('scan_barcodeless_ai'),
                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => _openObjectDetection(context, localization, cart, sharedCart, authProvider),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        readOnly: true,
                        label: localization.translate('laser_hint'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(20)),
                          child: Text(localization.translate('laser_hint'), style: GoogleFonts.outfit(color: Colors.white, fontSize: 13)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
            ),
          ),
          Expanded(
            flex: 2,
            child: _isBatchMode
                ? BatchReviewPanel(
                    batchItems: _batchItems,
                    localization: localization,
                    themeProvider: themeProvider,
                    cart: cart,
                    onClear: () => setState(() => _batchItems.clear()),
                    onDecrement: (idx) => setState(() {
                      if (_batchItems[idx].quantity > 1) {
                        _batchItems[idx].quantity--;
                      } else {
                        _batchItems.removeAt(idx);
                      }
                    }),
                    onIncrement: (idx) {
                      if (_batchItems[idx].quantity + 1 > _batchItems[idx].product.stockQuantity) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(localization.isTurkish ? 'Stok limitine ulaşıldı!' : 'Stock limit reached!'), duration: const Duration(seconds: 1)));
                        return;
                      }
                      setState(() => _batchItems[idx].quantity++);
                    },
                    onTransfer: () {
                      for (var item in _batchItems) {
                        if (sharedCart.isSharedMode) {
                          for (int q = 0; q < item.quantity; q++) {
                            sharedCart.addItem(item.product, authProvider.username ?? 'Müşteri');
                          }
                        } else {
                          cart.addProductWithQuantity(item.product, item.quantity);
                        }
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.teal.shade700,
                          content: Text(localization.isTurkish
                              ? 'Tüm seri ürünler sepete aktarıldı.'
                              : 'All batch products transferred to cart.'),
                        ),
                      );
                      setState(() => _batchItems.clear());
                    },
                  )
                : ManualEntryPanel(
                    localization: localization,
                    themeProvider: themeProvider,
                    onBarcodeDetected: (barcode) => _onBarcodeDetected(barcode, localization, cart, sharedCart, authProvider),
                  ),
          )
        ],
      ),
    );
  }

  Future<void> _openObjectDetection(
    BuildContext context, 
    LocalizationProvider localization,
    CartProvider cart,
    SharedCartProvider sharedCart,
    AuthProvider authProvider,
  ) async {
    final Product? detectedProduct = await showDialog<Product>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const ObjectDetectionDialog(),
    );

    if (!mounted) return;

    if (detectedProduct != null) {
      if (sharedCart.isSharedMode) {
        sharedCart.addItem(detectedProduct, authProvider.username ?? 'Katılımcı');
        _showSuccessSnackbar(localization.isTurkish
            ? '${detectedProduct.turkishName} ortak sepete eklendi.'
            : '${detectedProduct.name} added to shared cart.');
      } else {
        final success = cart.addItem(detectedProduct);
        if (success) {
          _showSuccessSnackbar(localization.isTurkish
              ? '${detectedProduct.turkishName} sepete eklendi.'
              : '${detectedProduct.name} added to cart.');
        } else {
          _showErrorSnackbar(
            localization.isTurkish ? 'Yetersiz stok!' : 'Insufficient stock!',
          );
        }
      }
    }
  }
}
