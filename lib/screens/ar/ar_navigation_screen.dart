import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/ar_navigation_provider.dart';
import '../../providers/localization_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/voice_assistant_provider.dart';
import 'widgets/ar_perspective_painter.dart';
import 'widgets/native_ar_view_container.dart';
import 'widgets/ar_calibration_overlay.dart';
import 'widgets/ar_hud_overlay.dart';
import 'widgets/ar_control_card.dart';

class ArNavigationScreen extends StatefulWidget {
  const ArNavigationScreen({super.key});

  @override
  State<ArNavigationScreen> createState() => _ArNavigationScreenState();
}

class _ArNavigationScreenState extends State<ArNavigationScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _showDebugInfo = false;
  bool _voiceGuidanceEnabled = true;
  bool _isAutoWalking = false;
  Timer? _autoWalkTimer;
  int? _lastActivePathIndex;
  bool? _lastCalibrated;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ArNavigationProvider>(context, listen: false).initializeAR();
    });
  }

  @override
  void dispose() {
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
    _autoWalkTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      final arProvider = Provider.of<ArNavigationProvider>(context, listen: false);
      final loc = Provider.of<LocalizationProvider>(context, listen: false);
      if (arProvider.isCalibrated && arProvider.activePathIndex < arProvider.currentPath.length - 1) {
        arProvider.simulateStep(loc.isTurkish);
      } else {
        _stopAutoWalk();
        setState(() => _isAutoWalking = false);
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
    final voiceAssistant = Provider.of<VoiceAssistantProvider>(context, listen: false);
    final isDark = theme.isDarkMode;

    if (arProvider.isCalibrated) {
      if (_lastCalibrated != true || _lastActivePathIndex != arProvider.activePathIndex) {
        _lastCalibrated = true;
        _lastActivePathIndex = arProvider.activePathIndex;
        if (_voiceGuidanceEnabled) {
          WidgetsBinding.instance.addPostFrameCallback((_) => voiceAssistant.speak(arProvider.navigationMessage, isTurkish: loc.isTurkish));
        }
      }
    } else {
      if (_lastCalibrated != false) {
        _lastCalibrated = false;
        _lastActivePathIndex = null;
        if (_voiceGuidanceEnabled) {
          WidgetsBinding.instance.addPostFrameCallback((_) => voiceAssistant.speak(arProvider.navigationMessage, isTurkish: loc.isTurkish));
        }
      }
    }

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: arProvider.renderMode == ArRenderMode.nativeSensors
                ? NativeArViewContainer(
                    arProvider: arProvider,
                    loc: loc,
                    pulseController: _pulseController,
                  )
                : Container(
                    color: const Color(0xFF020617),
                    child: AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return CustomPaint(
                          painter: ArPerspectivePainter(
                            isCalibrated: arProvider.isCalibrated,
                            path: arProvider.currentPath,
                            activeIndex: arProvider.activePathIndex,
                            userPos: arProvider.userPosition,
                            userHeading: arProvider.userHeading,
                            pulseValue: _pulseController.value,
                            layout: arProvider.layout,
                            isMoving: _isAutoWalking,
                            isTurkish: loc.isTurkish,
                            hasChest: arProvider.hasChest,
                            chestPos: arProvider.chestPosition,
                            hasObstacle: arProvider.hasObstacle,
                            obstaclePos: arProvider.obstaclePosition,
                          ),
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
                      Text(loc.translate('ar_initializing'), style: GoogleFonts.outfit(color: Colors.white, fontSize: 16)),
                    ],
                  ),
                ),
              ),
            ),
          if (!arProvider.isCalibrated && !arProvider.isInitializing) ArCalibrationOverlay(arProvider: arProvider, loc: loc, pulseController: _pulseController),
          if (arProvider.isCalibrated && !arProvider.isInitializing) ArHudOverlay(arProvider: arProvider, pulseController: _pulseController, showDebugInfo: _showDebugInfo),
          Positioned(top: MediaQuery.of(context).padding.top + 10, left: 16, right: 16, child: _buildHeader(context, arProvider, loc, isDark)),
          Positioned(
            bottom: 24,
            left: 16,
            right: 16,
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

  Widget _buildHeader(BuildContext context, ArNavigationProvider arProvider, LocalizationProvider loc, bool isDark) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final storeName = cart.activeStore != null ? cart.activeStore!.name : loc.translate('app_title');

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        CircleAvatar(backgroundColor: Colors.black54, child: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context))),
        Expanded(
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.teal.shade500.withValues(alpha: 0.3))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(storeName, style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: arProvider.isPlaneCalibrated ? Colors.greenAccent : Colors.amberAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        arProvider.isPlaneCalibrated
                            ? "LiDAR ● KALİBRE"
                            : loc.translate('ar_guidance_mode'),
                        style: GoogleFonts.shareTechMono(
                          color: arProvider.isPlaneCalibrated ? Colors.greenAccent : Colors.teal.shade300,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              backgroundColor: Colors.black54,
              child: IconButton(
                tooltip: loc.translate('ar_switch_mode'),
                icon: Icon(
                  arProvider.renderMode == ArRenderMode.nativeSensors ? Icons.view_in_ar : Icons.layers,
                  color: arProvider.renderMode == ArRenderMode.nativeSensors ? Colors.tealAccent : Colors.amberAccent,
                ),
                onPressed: () {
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
            ),
            const SizedBox(width: 8),
            CircleAvatar(backgroundColor: Colors.black54, child: IconButton(icon: Icon(_voiceGuidanceEnabled ? Icons.volume_up : Icons.volume_off, color: _voiceGuidanceEnabled ? Colors.teal.shade300 : Colors.white), onPressed: () => setState(() => _voiceGuidanceEnabled = !_voiceGuidanceEnabled))),
            const SizedBox(width: 8),
            CircleAvatar(backgroundColor: Colors.black54, child: IconButton(icon: Icon(_showDebugInfo ? Icons.bug_report : Icons.bug_report_outlined, color: _showDebugInfo ? Colors.teal.shade300 : Colors.white), onPressed: () => setState(() => _showDebugInfo = !_showDebugInfo))),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: arProvider.isCalibrated ? Colors.green.withValues(alpha: 0.2) : Colors.amber.withValues(alpha: 0.2), shape: BoxShape.circle, border: Border.all(color: arProvider.isCalibrated ? Colors.green.shade400 : Colors.amber.shade400, width: 1.5)),
              child: Icon(arProvider.isCalibrated ? Icons.gps_fixed : Icons.gps_off, color: arProvider.isCalibrated ? Colors.green.shade400 : Colors.amber.shade400, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}
