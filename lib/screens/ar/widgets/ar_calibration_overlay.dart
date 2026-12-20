import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/localization_provider.dart';

class ArCalibrationOverlay extends StatelessWidget {
  final ArNavigationProvider arProvider;
  final LocalizationProvider loc;
  final AnimationController pulseController;

  const ArCalibrationOverlay({
    super.key,
    required this.arProvider,
    required this.loc,
    required this.pulseController,
  });

  Widget _buildCornerBorder(Alignment alignment) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border(
            top: alignment == Alignment.topLeft || alignment == Alignment.topRight
                ? BorderSide(color: Colors.tealAccent.shade200, width: 3.5)
                : BorderSide.none,
            bottom: alignment == Alignment.bottomLeft ||
                    alignment == Alignment.bottomRight
                ? BorderSide(color: Colors.tealAccent.shade200, width: 3.5)
                : BorderSide.none,
            left: alignment == Alignment.topLeft ||
                    alignment == Alignment.bottomLeft
                ? BorderSide(color: Colors.tealAccent.shade200, width: 3.5)
                : BorderSide.none,
            right: alignment == Alignment.topRight ||
                    alignment == Alignment.bottomRight
                ? BorderSide(color: Colors.tealAccent.shade200, width: 3.5)
                : BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasRoute = arProvider.currentPath.isNotEmpty;

    return Positioned.fill(
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 70),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.teal.shade400.withValues(alpha: 0.7),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      color: Colors.black.withValues(alpha: 0.12),
                    ),
                    child: Stack(
                      children: [
                        _buildCornerBorder(Alignment.topLeft),
                        _buildCornerBorder(Alignment.topRight),
                        _buildCornerBorder(Alignment.bottomLeft),
                        _buildCornerBorder(Alignment.bottomRight),
                        Center(
                          child: Icon(
                            Icons.qr_code_2_rounded,
                            size: 64,
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: pulseController,
                          builder: (context, child) {
                            return Positioned(
                              top: pulseController.value * 198 + 10,
                              left: 14,
                              right: 14,
                              child: Container(
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: Colors.tealAccent.shade200,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.tealAccent
                                          .withValues(alpha: 0.65),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Text(
                      loc.isTurkish
                          ? "Koridor QR etiketini taratın veya gerçek mağaza rotasından başlatın"
                          : "Scan an aisle QR anchor or start directly from your store route",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 164,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasRoute)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                      icon: const Icon(Icons.explore_rounded, size: 20),
                      label: Text(
                        loc.isTurkish
                            ? "Gerçek Mağaza Rotasından Başla"
                            : "Start From Store Route",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      onPressed: () =>
                          arProvider.calibrateAtRouteStart(loc.isTurkish),
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFF0F172A).withValues(alpha: 0.78),
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.teal.shade300.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.qr_code_scanner, size: 17),
                      label: Text(
                        loc.isTurkish ? "Giriş QR" : "Entrance QR",
                        style: GoogleFonts.outfit(fontSize: 12.5),
                      ),
                      onPressed: () => arProvider.calibrateWithQR(
                        "scan_go_anchor_demo_0_1_90.0",
                        loc.isTurkish,
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFF0F172A).withValues(alpha: 0.78),
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.teal.shade300.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.qr_code_scanner, size: 17),
                      label: Text(
                        loc.isTurkish ? "Reyon 1 QR" : "Aisle 1 QR",
                        style: GoogleFonts.outfit(fontSize: 12.5),
                      ),
                      onPressed: () => arProvider.calibrateWithQR(
                        "scan_go_anchor_demo_3_5_0.0",
                        loc.isTurkish,
                      ),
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
