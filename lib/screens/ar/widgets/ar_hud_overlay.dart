import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/localization_provider.dart';

class ArHudOverlay extends StatelessWidget {
  final ArNavigationProvider arProvider;
  final AnimationController pulseController;
  final bool showDebugInfo;
  final double? cameraX;
  final double? cameraY;
  final double? effectiveHeading;

  const ArHudOverlay({
    super.key,
    required this.arProvider,
    required this.pulseController,
    required this.showDebugInfo,
    this.cameraX,
    this.cameraY,
    this.effectiveHeading,
  });

  String _getCardinalDirection(double heading) {
    final normalized = (heading % 360 + 360) % 360;
    if (normalized >= 337.5 || normalized < 22.5) return 'E';
    if (normalized >= 22.5 && normalized < 67.5) return 'SE';
    if (normalized >= 67.5 && normalized < 112.5) return 'S';
    if (normalized >= 112.5 && normalized < 157.5) return 'SW';
    if (normalized >= 157.5 && normalized < 202.5) return 'W';
    if (normalized >= 202.5 && normalized < 247.5) return 'NW';
    if (normalized >= 247.5 && normalized < 292.5) return 'N';
    return 'NE';
  }

  @override
  Widget build(BuildContext context) {
    final loc = Provider.of<LocalizationProvider>(context, listen: false);
    final heading = effectiveHeading ?? arProvider.userHeading;
    final camX = cameraX ?? arProvider.userPosition?.x.toDouble() ?? 0.0;
    final camY = cameraY ?? arProvider.userPosition?.y.toDouble() ?? 0.0;

    return Stack(
      children: [
        // Subtle perimeter pulse when temporary aisle obstacle is active
        if (arProvider.hasObstacle)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: pulseController,
                builder: (context, child) {
                  return Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.red.withValues(
                          alpha: 0.18 + pulseController.value * 0.25,
                        ),
                        width: 3,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

        // Top-right 2D Store Mini-Map Radar
        Positioned(
          top: 96,
          right: 16,
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFF0B1324).withValues(alpha: 0.82),
              border: Border.all(
                color: Colors.tealAccent.shade400.withValues(alpha: 0.55),
                width: 1.5,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedBuilder(
                    animation: pulseController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _StoreMiniMapPainter(
                          layout: arProvider.layout,
                          path: arProvider.currentPath,
                          activeIndex: arProvider.activePathIndex,
                          userX: camX,
                          userY: camY,
                          hasUser: arProvider.isCalibrated &&
                              (arProvider.userPosition != null ||
                                  cameraX != null),
                          headingDegrees: heading,
                          pulseValue: pulseController.value,
                        ),
                      );
                    },
                  ),
                  Positioned(
                    bottom: 6,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "${((heading % 360 + 360) % 360).toStringAsFixed(0)}° ${_getCardinalDirection(heading)}",
                          style: GoogleFonts.shareTechMono(
                            color: Colors.tealAccent.shade200,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Debug info telemetry pill
        if (showDebugInfo)
          Positioned(
            top: 218,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade800),
              ),
              child: Text(
                "TELEMETRY:\n"
                "Pos: ${camX.toStringAsFixed(2)}, ${camY.toStringAsFixed(2)}\n"
                "Heading: ${((heading % 360 + 360) % 360).toStringAsFixed(1)}°\n"
                "Node: ${arProvider.activePathIndex + 1} / ${arProvider.currentPath.length}\n"
                "Mode: ${arProvider.renderMode.name}",
                style: GoogleFonts.shareTechMono(
                  color: Colors.greenAccent,
                  fontSize: 10.5,
                ),
              ),
            ),
          ),

        // Non-blocking compact Obstacle Alert Banner (top-left next to mini-map)
        if (arProvider.hasObstacle)
          Positioned(
            top: 96,
            left: 16,
            right: 136,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1218).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.redAccent.shade200, width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: Colors.redAccent.shade200,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            loc.isTurkish ? 'Koridorda Engel' : 'Aisle Blocked',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      loc.isTurkish
                          ? 'Alternatif rota hazır.'
                          : 'Bypass route ready.',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent.shade400,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.alt_route_rounded, size: 16),
                        label: Text(
                          loc.isTurkish ? 'Rotayı Güncelle' : 'Bypass',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () {
                          arProvider.bypassObstacle(loc.isTurkish);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: Colors.teal.shade700,
                              content: Text(
                                loc.isTurkish
                                    ? 'Rota güncellendi! Engelin etrafından yönlendiriliyorsunuz.'
                                    : 'Route updated! Bypassing obstacle.',
                                style: GoogleFonts.outfit(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Non-blocking compact Promo/Reward Banner
        if (arProvider.hasChest && !arProvider.chestClaimed)
          Positioned(
            top: arProvider.hasObstacle ? 220 : 96,
            left: 16,
            right: 136,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF1E1B4B).withValues(alpha: 0.94),
                      const Color(0xFF311042).withValues(alpha: 0.94),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.shade400, width: 1.4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.32),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.card_giftcard_rounded,
                          size: 18,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            loc.isTurkish ? 'Reyon Fırsatı (%15)' : 'Aisle Perk (15%)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: arProvider.claimChest,
                          child: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Colors.white60,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            arProvider.chestCouponCode ?? 'AR-CHEST-15',
                            style: GoogleFonts.shareTechMono(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade300,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              final cart = Provider.of<CartProvider>(
                                context,
                                listen: false,
                              );
                              final success = cart.applyPromoCode(
                                arProvider.chestCouponCode ?? 'AR-CHEST-15',
                              );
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
                              loc.isTurkish ? 'Uygula' : 'Apply',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StoreMiniMapPainter extends CustomPainter {
  final List<List<int>> layout;
  final List<Point<int>> path;
  final int activeIndex;
  final double userX;
  final double userY;
  final bool hasUser;
  final double headingDegrees;
  final double pulseValue;

  _StoreMiniMapPainter({
    required this.layout,
    required this.path,
    required this.activeIndex,
    required this.userX,
    required this.userY,
    required this.hasUser,
    required this.headingDegrees,
    required this.pulseValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle radar rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.tealAccent.withValues(alpha: 0.14);
    canvas.drawCircle(center, size.width * 0.22, ringPaint);
    canvas.drawCircle(center, size.width * 0.38, ringPaint);

    if (layout.isEmpty || layout.first.isEmpty) {
      return;
    }

    final rows = layout.length;
    final cols = layout.first.length;
    final padding = 14.0;
    final mapW = size.width - padding * 2;
    final mapH = size.height - padding * 2;
    final cell = min(mapW / cols, mapH / rows);
    final offsetX = (size.width - cols * cell) / 2;
    final offsetY = (size.height - rows * cell) / 2;

    Offset toMap(double gx, double gy) {
      return Offset(
        offsetX + (gx + 0.5) * cell,
        offsetY + (gy + 0.5) * cell,
      );
    }

    // Store shelves & obstacles
    final shelfPaint = Paint()
      ..color = const Color(0xFF475569).withValues(alpha: 0.72);
    final gatePaint = Paint()
      ..color = const Color(0xFF14B8A6).withValues(alpha: 0.35);

    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        final v = layout[y][x];
        if (v == 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                offsetX + x * cell + 0.8,
                offsetY + y * cell + 0.8,
                max(2.0, cell - 1.6),
                max(2.0, cell - 1.6),
              ),
              const Radius.circular(1.5),
            ),
            shelfPaint,
          );
        } else if (v == 2 || v == 3) {
          canvas.drawRect(
            Rect.fromLTWH(offsetX + x * cell, offsetY + y * cell, cell, cell),
            gatePaint,
          );
        }
      }
    }

    // Route polyline
    if (path.length >= 2) {
      final pastPath = Path();
      final upcomingPath = Path();
      final clampIdx = activeIndex.clamp(0, path.length - 1);

      for (int i = 0; i <= clampIdx; i++) {
        final p = toMap(path[i].x.toDouble(), path[i].y.toDouble());
        if (i == 0) {
          pastPath.moveTo(p.dx, p.dy);
        } else {
          pastPath.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        pastPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..color = Colors.white24,
      );

      for (int i = clampIdx; i < path.length; i++) {
        final p = toMap(path[i].x.toDouble(), path[i].y.toDouble());
        if (i == clampIdx) {
          upcomingPath.moveTo(p.dx, p.dy);
        } else {
          upcomingPath.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        upcomingPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.tealAccent.shade200,
      );
    }

    // Target destination marker
    if (path.isNotEmpty) {
      final targetPt = toMap(path.last.x.toDouble(), path.last.y.toDouble());
      canvas.drawCircle(
        targetPt,
        3.5 + pulseValue * 3.0,
        Paint()..color = const Color(0xFFFF6B35).withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        targetPt,
        3.2,
        Paint()..color = const Color(0xFFFF6B35),
      );
    }

    // Live user marker + directional FOV cone
    if (hasUser) {
      final uPt = toMap(userX, userY);
      final rad = headingDegrees * pi / 180.0;
      const fovHalf = 0.45;
      final coneLen = max(14.0, cell * 2.2);

      final fovPath = Path()
        ..moveTo(uPt.dx, uPt.dy)
        ..lineTo(
          uPt.dx + cos(rad - fovHalf) * coneLen,
          uPt.dy + sin(rad - fovHalf) * coneLen,
        )
        ..lineTo(
          uPt.dx + cos(rad + fovHalf) * coneLen,
          uPt.dy + sin(rad + fovHalf) * coneLen,
        )
        ..close();

      canvas.drawPath(
        fovPath,
        Paint()..color = Colors.tealAccent.withValues(alpha: 0.30),
      );
      canvas.drawCircle(uPt, 4.4, Paint()..color = Colors.white);
      canvas.drawCircle(uPt, 2.8, Paint()..color = const Color(0xFF0D9488));
    }
  }

  @override
  bool shouldRepaint(covariant _StoreMiniMapPainter oldDelegate) {
    return oldDelegate.userX != userX ||
        oldDelegate.userY != userY ||
        oldDelegate.headingDegrees != headingDegrees ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.path.length != path.length;
  }
}
