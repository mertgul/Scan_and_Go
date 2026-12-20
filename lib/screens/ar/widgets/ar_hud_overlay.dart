import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/localization_provider.dart';
import '../../../providers/cart_provider.dart';

class ArHudOverlay extends StatelessWidget {
  final ArNavigationProvider arProvider;
  final AnimationController pulseController;
  final bool showDebugInfo;

  const ArHudOverlay({
    super.key,
    required this.arProvider,
    required this.pulseController,
    required this.showDebugInfo,
  });

  String _getCardinalDirection(double heading) {
    heading = (heading % 360 + 360) % 360;
    if (heading >= 337.5 || heading < 22.5) return 'N';
    if (heading >= 22.5 && heading < 67.5) return 'NE';
    if (heading >= 67.5 && heading < 112.5) return 'E';
    if (heading >= 112.5 && heading < 157.5) return 'SE';
    if (heading >= 157.5 && heading < 202.5) return 'S';
    if (heading >= 202.5 && heading < 247.5) return 'SW';
    if (heading >= 247.5 && heading < 292.5) return 'W';
    return 'NW';
  }

  @override
  Widget build(BuildContext context) {
    final loc = Provider.of<LocalizationProvider>(context, listen: false);

    return Stack(
      children: [
        // Flashing screen border for obstacle alerts
        if (arProvider.hasObstacle)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: pulseController,
              builder: (context, child) {
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.3 + pulseController.value * 0.4),
                      width: 4,
                    ),
                  ),
                );
              },
            ),
          ),

        Positioned(
          top: 100,
          right: 16,
          child: Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              border: Border.all(color: Colors.teal.shade400.withValues(alpha: 0.6), width: 1.5),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.teal.shade500.withValues(alpha: 0.2), blurRadius: 12)],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: pulseController,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: pulseController.value * 2 * pi,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(
                              colors: [Colors.teal.shade400.withValues(alpha: 0.25), Colors.teal.shade400.withValues(alpha: 0.0)],
                              stops: const [0.15, 1.0],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Container(width: 60, height: 60, decoration: BoxDecoration(border: Border.all(color: Colors.teal.shade800.withValues(alpha: 0.4), width: 0.8), shape: BoxShape.circle)),
                  Container(width: 30, height: 30, decoration: BoxDecoration(border: Border.all(color: Colors.teal.shade800.withValues(alpha: 0.4), width: 0.8), shape: BoxShape.circle)),
                  Transform.rotate(
                    angle: -arProvider.userHeading * pi / 180,
                    child: const Stack(
                      children: [
                        Positioned(top: 6, left: 0, right: 0, child: Center(child: Text("N", style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)))),
                        Positioned(bottom: 6, left: 0, right: 0, child: Center(child: Text("S", style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)))),
                        Positioned(left: 6, top: 0, bottom: 0, child: Center(child: Text("W", style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)))),
                        Positioned(right: 6, top: 0, bottom: 0, child: Center(child: Text("E", style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)))),
                      ],
                    ),
                  ),
                  Icon(Icons.navigation, color: Colors.teal.shade300, size: 24),
                  Positioned(
                    bottom: 14,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          "${arProvider.userHeading.toStringAsFixed(0)}° ${_getCardinalDirection(arProvider.userHeading)}",
                          style: GoogleFonts.shareTechMono(color: Colors.teal.shade200, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Debug panel overlay
        if (showDebugInfo)
          Positioned(
            top: 210,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade800)),
              child: Text(
                "DEBUG INFO:\n"
                "User Pos: ${arProvider.userPosition?.x}, ${arProvider.userPosition?.y}\n"
                "Heading: ${arProvider.userHeading.toStringAsFixed(1)}°\n"
                "Path Node Index: ${arProvider.activePathIndex} / ${arProvider.currentPath.length}\n"
                "Path Total: ${arProvider.currentPath.length} nodes",
                style: GoogleFonts.shareTechMono(color: Colors.greenAccent, fontSize: 11),
              ),
            ),
          ),

        // Center Obstacle Warning Dialog
        if (arProvider.hasObstacle)
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.red.shade600, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withValues(alpha: 0.3),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.warning_amber_rounded, size: 48, color: Colors.red.shade500),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    loc.isTurkish ? 'ENGEL TESPİT EDİLDİ!' : 'OBSTACLE DETECTED!',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc.isTurkish
                        ? 'Koridor üzerinde geçici bir engel bulunuyor. Yapay zeka ile engelin etrafından dolanmak için rotayı yeniden hesaplayın.'
                        : 'A temporary obstacle is blocking the aisle. Recalculate route to bypass using AI.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey.shade400, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.psychology, size: 20),
                    label: Text(
                      loc.isTurkish ? 'Rotayı Yeniden Hesapla (AI)' : 'Recalculate Route (AI)',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    onPressed: () {
                      arProvider.bypassObstacle(loc.isTurkish);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.teal.shade700,
                          content: Text(
                            loc.isTurkish ? 'Rota güncellendi! Engelin etrafından yönlendiriliyorsunuz.' : 'Route updated! Bypassing obstacle.',
                            style: GoogleFonts.outfit(),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

        // Center Chest Found Dialog
        if (arProvider.hasChest && !arProvider.chestClaimed)
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1B4B), Color(0xFF311042)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.amber.shade500, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withValues(alpha: 0.25),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: pulseController,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: 1.0 + 0.08 * sin(pulseController.value * 2 * pi),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.card_giftcard, size: 48, color: Colors.amber),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    loc.isTurkish ? 'AR Hazine Sandığı Bulundu! 🎁' : 'AR Treasure Chest Found! 🎁',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc.isTurkish
                        ? 'Tebrikler! Koridorda gezerken gizlenmiş bir sandık keşfettiniz. Fırın reyonunda geçerli %15 indirim kazandınız!'
                        : 'Congratulations! You found a hidden chest while browsing the aisle. Get 15% off Bakery products!',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey.shade300, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      arProvider.chestCouponCode ?? 'AR-CHEST-15',
                      style: GoogleFonts.shareTechMono(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.amber,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => arProvider.claimChest(),
                          child: Text(
                            loc.isTurkish ? 'Kapat' : 'Close',
                            style: GoogleFonts.outfit(color: Colors.grey.shade400),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber,
                            foregroundColor: Colors.black,
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            final cart = Provider.of<CartProvider>(context, listen: false);
                            final success = cart.applyPromoCode(arProvider.chestCouponCode ?? 'AR-CHEST-15');
                            arProvider.claimChest();
                            if (success) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: Colors.teal.shade700,
                                  content: Text(
                                    loc.isTurkish
                                        ? 'AR Hazine kuponu başarıyla uygulandı!'
                                        : 'AR Treasure coupon successfully applied!',
                                    style: GoogleFonts.outfit(),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            loc.isTurkish ? 'Kuponu Uygula' : 'Apply Coupon',
                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
