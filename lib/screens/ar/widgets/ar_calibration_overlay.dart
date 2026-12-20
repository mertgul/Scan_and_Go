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

  Widget _buildCornerBorder(Alignment alignment, double radiusLeft, double radiusRight) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border(
            top: alignment == Alignment.topLeft || alignment == Alignment.topRight
                ? BorderSide(color: Colors.teal.shade300, width: 4)
                : BorderSide.none,
            bottom: alignment == Alignment.bottomLeft || alignment == Alignment.bottomRight
                ? BorderSide(color: Colors.teal.shade300, width: 4)
                : BorderSide.none,
            left: alignment == Alignment.topLeft || alignment == Alignment.bottomLeft
                ? BorderSide(color: Colors.teal.shade300, width: 4)
                : BorderSide.none,
            right: alignment == Alignment.topRight || alignment == Alignment.bottomRight
                ? BorderSide(color: Colors.teal.shade300, width: 4)
                : BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.teal.shade400, width: 2),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Stack(
                    children: [
                      _buildCornerBorder(Alignment.topLeft, 24, 0),
                      _buildCornerBorder(Alignment.topRight, 0, 24),
                      _buildCornerBorder(Alignment.bottomLeft, 24, 24),
                      _buildCornerBorder(Alignment.bottomRight, 24, 24),
                      AnimatedBuilder(
                        animation: pulseController,
                        builder: (context, child) {
                          return Positioned(
                            top: pulseController.value * 230 + 10,
                            left: 15,
                            right: 15,
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: Colors.red.shade400,
                                boxShadow: [BoxShadow(color: Colors.red.withValues(alpha: 0.5), blurRadius: 8, spreadRadius: 2)],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    loc.isTurkish ? "En Yakın Yön QR Kodunu Vizöre Alın" : "Align nearest direction QR code with camera",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(color: Colors.white70, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 200,
            left: 0,
            right: 0,
            child: Center(
              child: Wrap(
                spacing: 12,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.teal.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(loc.isTurkish ? "Girişi Simüle Et" : "Simulate Entrance QR"),
                    onPressed: () => arProvider.calibrateWithQR("scan_go_anchor_demo_0_1_90.0", loc.isTurkish),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey.shade700, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(loc.isTurkish ? "Reyon 1 Simüle Et" : "Simulate Aisle 1 QR"),
                    onPressed: () => arProvider.calibrateWithQR("scan_go_anchor_demo_3_5_0.0", loc.isTurkish),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
