import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../models/product.dart';
import '../../providers/ar_navigation_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/voice_assistant_provider.dart';
import '../../services/database_service.dart';
import '../../utils/pathfinder.dart';
import 'widgets/ar_calibration_overlay.dart';
import 'widgets/ar_control_card.dart';
import 'widgets/ar_hud_overlay.dart';
import 'widgets/ar_perspective_painter.dart';
import 'widgets/native_ar_view_container.dart';

class ArNavigationScreen extends StatefulWidget {
  const ArNavigationScreen({super.key});

  @override
  State<ArNavigationScreen> createState() => _ArNavigationScreenState();
}

class _ArNavigationScreenState extends State<ArNavigationScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Ticker _motionTicker;

  bool _showDebugInfo = false;
  bool _voiceGuidanceEnabled = true;
  bool _isAutoWalking = false;
  Timer? _autoWalkTimer;
  int? _lastActivePathIndex;
  bool? _lastCalibrated;

  // 60 FPS smooth camera interpolation + interactive look-around
  double? _smoothX;
  double? _smoothY;
  double _smoothHeading = 0.0;
  double _yawOffset = 0.0;
  double _pitchOffset = 0.0;
  Duration? _lastTickElapsed;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _motionTicker = createTicker(_onTick)..start();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final arProvider =
          Provider.of<ArNavigationProvider>(context, listen: false);
      arProvider.initializeAR();
      _ensureRealRouteLoaded(arProvider);
    });
  }

  void _ensureRealRouteLoaded(ArNavigationProvider arProvider) {
    if (arProvider.currentPath.isNotEmpty && arProvider.layout.isNotEmpty) {
      return;
    }

    final cart = Provider.of<CartProvider>(context, listen: false);
    final loc = Provider.of<LocalizationProvider>(context, listen: false);
    final layout = cart.activeStore?.mapLayout ?? Pathfinder.getDefaultLayout();
    if (layout.isEmpty || layout.first.isEmpty) return;

    Point<int> entry = const Point<int>(0, 0);
    Point<int> exit = Point<int>(layout.first.length - 1, 0);
    for (int y = 0; y < layout.length; y++) {
      for (int x = 0; x < layout[y].length; x++) {
        if (layout[y][x] == Pathfinder.entryGate) {
          entry = Point<int>(x, y);
        } else if (layout[y][x] == Pathfinder.exitGate) {
          exit = Point<int>(x, y);
        }
      }
    }

    final List<Map<String, dynamic>> stops = [];
    Product? primaryProduct = arProvider.targetProduct;

    if (cart.items.isNotEmpty) {
      for (final item in cart.items) {
        final p = item.product;
        if (p.aisleX != null && p.aisleY != null) {
          primaryProduct ??= p;
          stops.add({
            'point': Point<int>(p.aisleX!, p.aisleY!),
            'label': loc.isTurkish ? p.turkishName : p.name,
          });
        }
      }
    }

    if (stops.isEmpty) {
      final dbProducts = DatabaseService.products
          .where((p) => p.aisleX != null && p.aisleY != null)
          .take(2)
          .toList();
      for (final p in dbProducts) {
        primaryProduct ??= p;
        stops.add({
          'point': Point<int>(p.aisleX!, p.aisleY!),
          'label': loc.isTurkish ? p.turkishName : p.name,
        });
      }
    }

    List<Point<int>> resolvedPath;
    String targetLabel;

    if (stops.isNotEmpty) {
      final routeData = Pathfinder.optimizeRoute(
        grid: layout,
        entry: entry,
        exit: exit,
        itemsToVisit: stops,
      );
      resolvedPath = List<Point<int>>.from(routeData['path'] as List);
      targetLabel = primaryProduct != null
          ? (loc.isTurkish
              ? primaryProduct.turkishName
              : primaryProduct.name)
          : (loc.isTurkish ? 'Çıkış Turnikesi' : 'Exit Checkout');
    } else {
      resolvedPath = Pathfinder.findPath(
        layout,
        Pathfinder.getClosestWalkable(layout, entry),
        Pathfinder.getClosestWalkable(layout, exit),
      );
      targetLabel = loc.isTurkish ? 'Çıkış Turnikesi' : 'Exit Checkout';
    }

    if (resolvedPath.isNotEmpty) {
      arProvider.setPath(
        resolvedPath,
        targetLabel,
        loc.isTurkish,
        layout: layout,
        targetProduct: primaryProduct,
      );
    }
  }

  void _onTick(Duration elapsed) {
    final prev = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (prev == null || !mounted) return;

    final dt = ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    final arProvider = Provider.of<ArNavigationProvider>(context, listen: false);

    if (!arProvider.isCalibrated || arProvider.userPosition == null) {
      if (_smoothX != null || _smoothY != null) {
        setState(() {
          _smoothX = null;
          _smoothY = null;
        });
      }
      return;
    }

    final tx = arProvider.userPosition!.x.toDouble();
    final ty = arProvider.userPosition!.y.toDouble();
    final th = arProvider.userHeading;

    if (_smoothX == null || _smoothY == null) {
      setState(() {
        _smoothX = tx;
        _smoothY = ty;
        _smoothHeading = th;
      });
      return;
    }

    final dx = tx - _smoothX!;
    final dy = ty - _smoothY!;
    final dAngle = ((th - _smoothHeading + 540.0) % 360.0) - 180.0;

    // Teleport snap if distance is large (e.g., QR anchor jump)
    if (dx * dx + dy * dy > 12.0) {
      setState(() {
        _smoothX = tx;
        _smoothY = ty;
        _smoothHeading = th;
      });
      return;
    }

    if (dx.abs() < 0.002 && dy.abs() < 0.002 && dAngle.abs() < 0.05) {
      if (_smoothX != tx || _smoothY != ty || _smoothHeading != th) {
        setState(() {
          _smoothX = tx;
          _smoothY = ty;
          _smoothHeading = th;
        });
      }
      return;
    }

    final posAlpha = 1.0 - exp(-dt * 4.8);
    final rotAlpha = 1.0 - exp(-dt * 6.5);

    setState(() {
      _smoothX = _smoothX! + dx * posAlpha;
      _smoothY = _smoothY! + dy * posAlpha;
      _smoothHeading = (_smoothHeading + dAngle * rotAlpha + 360.0) % 360.0;
    });
  }

  @override
  void dispose() {
    _motionTicker.dispose();
    _pulseController.dispose();
    _stopAutoWalk();
    super.dispose();
  }

  void _toggleAutoWalk() {
    setState(() {
      _isAutoWalking = !_isAutoWalking;
      if (_isAutoWalking) {
        _startAutoWalk();
      } else {
        _stopAutoWalk();
      }
    });
  }

  void _startAutoWalk() {
    _autoWalkTimer?.cancel();
    _autoWalkTimer = Timer.periodic(const Duration(milliseconds: 1100), (timer) {
      if (!mounted) return;
      final arProvider =
          Provider.of<ArNavigationProvider>(context, listen: false);
      final loc = Provider.of<LocalizationProvider>(context, listen: false);
      if (arProvider.isCalibrated &&
          !arProvider.hasObstacle &&
          arProvider.activePathIndex < arProvider.currentPath.length - 1) {
        arProvider.simulateStep(loc.isTurkish);
      } else if (arProvider.hasObstacle) {
        // Wait cleanly while obstacle alert banner is displayed
      } else {
        _stopAutoWalk();
        if (mounted) {
          setState(() => _isAutoWalking = false);
        }
      }
    });
  }

  void _stopAutoWalk() {
    _autoWalkTimer?.cancel();
    _autoWalkTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final arProvider = Provider.of<ArNavigationProvider>(context);
    final loc = Provider.of<LocalizationProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final voiceAssistant =
        Provider.of<VoiceAssistantProvider>(context, listen: false);
    final isDark = theme.isDarkMode;

    if (arProvider.isCalibrated) {
      if (_lastCalibrated != true ||
          _lastActivePathIndex != arProvider.activePathIndex) {
        _lastCalibrated = true;
        _lastActivePathIndex = arProvider.activePathIndex;
        if (_voiceGuidanceEnabled) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => voiceAssistant.speak(
              arProvider.navigationMessage,
              isTurkish: loc.isTurkish,
            ),
          );
        }
      }
    } else {
      if (_lastCalibrated != false) {
        _lastCalibrated = false;
        _lastActivePathIndex = null;
        if (_voiceGuidanceEnabled) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => voiceAssistant.speak(
              arProvider.navigationMessage,
              isTurkish: loc.isTurkish,
            ),
          );
        }
      }
    }

    final camX = _smoothX ?? arProvider.userPosition?.x.toDouble();
    final camY = _smoothY ?? arProvider.userPosition?.y.toDouble();
    final baseHeading = arProvider.isCalibrated
        ? _smoothHeading
        : arProvider.userHeading;
    final effectiveHeading = (baseHeading + _yawOffset + 360.0) % 360.0;
    final isCurrentlyMoving = _isAutoWalking ||
        (camX != null &&
            camY != null &&
            arProvider.userPosition != null &&
            ((camX - arProvider.userPosition!.x).abs() > 0.03 ||
                (camY - arProvider.userPosition!.y).abs() > 0.03));
    final hasLookOffset = _yawOffset.abs() > 1.5 || _pitchOffset.abs() > 3.0;
    final shelfProducts = DatabaseService.products;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanUpdate: (details) {
                setState(() {
                  _yawOffset =
                      (_yawOffset + details.delta.dx * 0.28).clamp(-70.0, 70.0);
                  _pitchOffset = (_pitchOffset + details.delta.dy * 0.35)
                      .clamp(-75.0, 75.0);
                });
              },
              child: arProvider.renderMode == ArRenderMode.nativeSensors
                  ? NativeArViewContainer(
                      arProvider: arProvider,
                      loc: loc,
                      pulseController: _pulseController,
                      cameraX: camX,
                      cameraY: camY,
                      effectiveHeading: effectiveHeading,
                      horizonOffset: _pitchOffset,
                      isMoving: isCurrentlyMoving,
                      isDarkMode: isDark,
                      shelfProducts: shelfProducts,
                    )
                  : AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return CustomPaint(
                          painter: ArPerspectivePainter(
                            isCalibrated: arProvider.isCalibrated,
                            path: arProvider.currentPath,
                            activeIndex: arProvider.activePathIndex,
                            userPos: arProvider.userPosition,
                            userHeading: effectiveHeading,
                            pulseValue: _pulseController.value,
                            layout: arProvider.layout,
                            isMoving: isCurrentlyMoving,
                            isTurkish: loc.isTurkish,
                            hasChest: arProvider.hasChest,
                            chestPos: arProvider.chestPosition,
                            hasObstacle: arProvider.hasObstacle,
                            obstaclePos: arProvider.obstaclePosition,
                            cameraX: camX,
                            cameraY: camY,
                            horizonOffset: _pitchOffset,
                            targetLabel: arProvider.currentTargetLabel,
                            remainingDistance: arProvider.remainingDistance,
                            targetProduct: arProvider.targetProduct,
                            shelfProducts: shelfProducts,
                            isCameraActive: false,
                            isDarkMode: isDark,
                          ),
                          child: const SizedBox.expand(),
                        );
                      },
                    ),
            ),
          ),
          if (arProvider.isInitializing)
            Positioned.fill(
              child: Container(
                color: Colors.black87,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Colors.teal.shade400),
                      const SizedBox(height: 16),
                      Text(
                        loc.translate('ar_initializing'),
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!arProvider.isCalibrated && !arProvider.isInitializing)
            ArCalibrationOverlay(
              arProvider: arProvider,
              loc: loc,
              pulseController: _pulseController,
            ),
          if (arProvider.isCalibrated && !arProvider.isInitializing)
            ArHudOverlay(
              arProvider: arProvider,
              pulseController: _pulseController,
              showDebugInfo: _showDebugInfo,
              cameraX: camX,
              cameraY: camY,
              effectiveHeading: effectiveHeading,
            ),
          if (hasLookOffset && arProvider.isCalibrated)
            Positioned(
              bottom: 205,
              left: 0,
              right: 0,
              child: Center(
                child: ActionChip(
                  avatar: const Icon(
                    Icons.center_focus_strong_rounded,
                    size: 16,
                    color: Colors.tealAccent,
                  ),
                  label: Text(
                    loc.isTurkish ? 'Rotaya Hizala' : 'Re-center',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: const Color(0xFF0F172A).withValues(alpha: 0.85),
                  side: BorderSide(
                    color: Colors.tealAccent.withValues(alpha: 0.45),
                  ),
                  onPressed: () {
                    setState(() {
                      _yawOffset = 0.0;
                      _pitchOffset = 0.0;
                    });
                  },
                ),
              ),
            ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            right: 12,
            child: _buildHeader(context, arProvider, loc),
          ),
          Positioned(
            bottom: 18,
            left: 14,
            right: 14,
            child: ArControlCard(
              arProvider: arProvider,
              loc: loc,
              pulseController: _pulseController,
              isAutoWalking: _isAutoWalking,
              onToggleAutoWalk: _toggleAutoWalk,
              onSimulateStep: () {
                _stopAutoWalk();
                setState(() => _isAutoWalking = false);
                arProvider.simulateStep(loc.isTurkish);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ArNavigationProvider arProvider,
    LocalizationProvider loc,
  ) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final storeName = cart.activeStore != null
        ? cart.activeStore!.name
        : loc.translate('app_title');

    return Row(
      children: [
        _HeaderCircleButton(
          icon: Icons.arrow_back_rounded,
          color: Colors.white,
          onTap: () => Navigator.pop(context),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.teal.shade400.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  storeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: arProvider.isCalibrated
                            ? Colors.greenAccent
                            : Colors.amberAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        arProvider.isPlaneCalibrated
                            ? (arProvider.isCalibrated
                                ? "AR • LIVE"
                                : "LiDAR READY")
                            : loc.translate('ar_guidance_mode'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.shareTechMono(
                          color: arProvider.isPlaneCalibrated
                              ? Colors.greenAccent
                              : Colors.tealAccent.shade200,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HeaderIconButton(
                tooltip: loc.translate('ar_switch_mode'),
                icon: arProvider.renderMode == ArRenderMode.nativeSensors
                    ? Icons.view_in_ar
                    : Icons.layers,
                color: arProvider.renderMode == ArRenderMode.nativeSensors
                    ? Colors.tealAccent
                    : Colors.amberAccent,
                onTap: () {
                  arProvider.toggleRenderMode();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        arProvider.renderMode == ArRenderMode.nativeSensors
                            ? loc.translate('ar_mode_native')
                            : loc.translate('ar_mode_canvas'),
                      ),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
              ),
              _HeaderIconButton(
                icon: _voiceGuidanceEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                color: _voiceGuidanceEnabled
                    ? Colors.tealAccent.shade200
                    : Colors.white70,
                onTap: () => setState(
                  () => _voiceGuidanceEnabled = !_voiceGuidanceEnabled,
                ),
              ),
              _HeaderIconButton(
                icon: _showDebugInfo
                    ? Icons.bug_report
                    : Icons.bug_report_outlined,
                color: _showDebugInfo
                    ? Colors.tealAccent.shade200
                    : Colors.white70,
                onTap: () => setState(() => _showDebugInfo = !_showDebugInfo),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HeaderCircleButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F172A).withValues(alpha: 0.78),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  const _HeaderIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final btn = InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(icon, color: color, size: 19),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}
