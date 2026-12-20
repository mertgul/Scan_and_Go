import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../models/product.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/localization_provider.dart';
import 'ar_perspective_painter.dart';

/// Canlı arka kamera akışı + şeffaf AR katmanı (ve kamera yoksa gerçekçi 3D mağaza sahnesi).
class NativeArViewContainer extends StatefulWidget {
  final ArNavigationProvider arProvider;
  final LocalizationProvider loc;
  final AnimationController pulseController;
  final double? cameraX;
  final double? cameraY;
  final double? effectiveHeading;
  final double horizonOffset;
  final bool isMoving;
  final bool isDarkMode;
  final List<Product> shelfProducts;

  const NativeArViewContainer({
    super.key,
    required this.arProvider,
    required this.loc,
    required this.pulseController,
    this.cameraX,
    this.cameraY,
    this.effectiveHeading,
    this.horizonOffset = 0.0,
    this.isMoving = false,
    this.isDarkMode = false,
    this.shelfProducts = const [],
  });

  @override
  State<NativeArViewContainer> createState() => _NativeArViewContainerState();
}

class _NativeArViewContainerState extends State<NativeArViewContainer> {
  MobileScannerController? _cameraController;
  bool _cameraAvailable = false;
  bool _handlingQr = false;

  @override
  void initState() {
    super.initState();
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    if (isMobile) {
      try {
        _cameraController = MobileScannerController(
          detectionSpeed: DetectionSpeed.noDuplicates,
          facing: CameraFacing.back,
          torchEnabled: false,
          autoStart: false,
        );
        _cameraController!.start().then((_) {
          if (mounted) {
            setState(() => _cameraAvailable = true);
            widget.arProvider.onPlaneDetected(-1.32);
          }
        }).catchError((e) {
          if (kDebugMode) debugPrint("AR Camera not available: $e");
          if (mounted) {
            setState(() => _cameraAvailable = false);
            widget.arProvider.onPlaneDetected(-1.32);
          }
        });
      } catch (_) {
        _cameraAvailable = false;
        widget.arProvider.onPlaneDetected(-1.32);
      }
    } else {
      _cameraAvailable = false;
      widget.arProvider.onPlaneDetected(-1.32);
    }
  }

  @override
  void dispose() {
    try {
      _cameraController?.dispose();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _onQrDetected(BarcodeCapture capture) async {
    if (_handlingQr || widget.arProvider.isCalibrated) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.startsWith('scan_go_anchor_')) {
        _handlingQr = true;
        await widget.arProvider.calibrateWithQR(raw, widget.loc.isTurkish);
        if (mounted) {
          setState(() => _handlingQr = false);
        }
        return;
      }
    }
  }

  void _handleTap(TapUpDetails details) {
    final ar = widget.arProvider;
    if (!ar.isCalibrated || ar.userPosition == null) return;

    if (ar.hasChest && ar.chestPosition != null && !ar.chestClaimed) {
      ar.claimChest();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.loc.translate('ar_chest_unlocked'),
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.amber.shade800,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final ar = widget.arProvider;

    return GestureDetector(
      onTapUp: _handleTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_cameraAvailable && _cameraController != null)
            MobileScanner(
              controller: _cameraController!,
              fit: BoxFit.cover,
              onDetect: _onQrDetected,
              errorBuilder: (context, error, child) => const SizedBox.expand(),
            ),
          if (_cameraAvailable)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.42),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.48),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          AnimatedBuilder(
            animation: widget.pulseController,
            builder: (context, child) {
              return CustomPaint(
                size: size,
                painter: ArPerspectivePainter(
                  isCalibrated: ar.isCalibrated,
                  path: ar.currentPath,
                  activeIndex: ar.activePathIndex,
                  userPos: ar.userPosition,
                  userHeading: widget.effectiveHeading ?? ar.userHeading,
                  pulseValue: widget.pulseController.value,
                  layout: ar.layout,
                  isMoving: widget.isMoving,
                  isTurkish: widget.loc.isTurkish,
                  hasChest: ar.hasChest,
                  chestPos: ar.chestPosition,
                  hasObstacle: ar.hasObstacle,
                  obstaclePos: ar.obstaclePosition,
                  cameraX: widget.cameraX,
                  cameraY: widget.cameraY,
                  horizonOffset: widget.horizonOffset,
                  targetLabel: ar.currentTargetLabel,
                  remainingDistance: ar.remainingDistance,
                  targetProduct: ar.targetProduct,
                  shelfProducts: widget.shelfProducts,
                  isCameraActive: _cameraAvailable,
                  isDarkMode: widget.isDarkMode,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
