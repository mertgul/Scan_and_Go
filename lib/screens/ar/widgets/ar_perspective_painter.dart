import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import 'ar_camera_projection.dart';
import 'ar_particle_drawer.dart';
import 'ar_shelf_drawer.dart';

/// Birleşik AR Sahne Motoru:
/// - Kamera aktifken (`isCameraActive == true`) canlı kamera görüntüsü üzerine
///   oturtulmuş şeffaf AR zemin şeridi, hedef vurgusu ve ürün kartı çizer.
/// - Simülasyon modunda (`isCameraActive == false`) modern, aydınlık mimari
///   bir süpermarket koridoru (tavan LED'leri, cilalı zemin, çok katlı reyonlar,
///   ürün paketleri ve fiyat şeritleri) üzerinde AR rotasını gösterir.
class ArPerspectivePainter extends CustomPainter {
  final bool isCalibrated;
  final List<Point<int>> path;
  final int activeIndex;
  final Point<int>? userPos;
  final double userHeading;
  final double pulseValue;
  final List<List<int>> layout;
  final bool isMoving;
  final bool isTurkish;
  final bool hasChest;
  final Point<int>? chestPos;
  final bool hasObstacle;
  final Point<int>? obstaclePos;

  // Gelişmiş gerçek-veri & akıcı kamera alanları (geriye dönük opsiyonel)
  final double? cameraX;
  final double? cameraY;
  final double horizonOffset;
  final String? targetLabel;
  final double? remainingDistance;
  final Product? targetProduct;
  final List<Product> shelfProducts;
  final bool isCameraActive;
  final bool isDarkMode;

  ArPerspectivePainter({
    required this.isCalibrated,
    required this.path,
    required this.activeIndex,
    required this.userPos,
    required this.userHeading,
    required this.pulseValue,
    required this.layout,
    required this.isMoving,
    required this.isTurkish,
    required this.hasChest,
    this.chestPos,
    required this.hasObstacle,
    this.obstaclePos,
    this.cameraX,
    this.cameraY,
    this.horizonOffset = 0.0,
    this.targetLabel,
    this.remainingDistance,
    this.targetProduct,
    this.shelfProducts = const [],
    this.isCameraActive = false,
    this.isDarkMode = false,
  });

  double get _effectiveX => cameraX ?? (userPos?.x.toDouble() ?? 0.0);
  double get _effectiveY => cameraY ?? (userPos?.y.toDouble() ?? 0.0);
  bool get _hasOrigin => (cameraX != null && cameraY != null) || userPos != null;

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;
    final double bobbing = (isCalibrated && isMoving) ? sin(pulseValue * 4 * pi) * 3.0 : 0.0;
    final double horizonY = (height * 0.43 + horizonOffset + bobbing).clamp(height * 0.22, height * 0.65);

    final projection = ArCameraProjection(
      width: width,
      height: height,
      userPos: userPos,
      cameraX: cameraX,
      cameraY: cameraY,
      headingDegrees: userHeading,
      horizonY: horizonY,
    );

    if (!isCameraActive) {
      _drawStoreCeiling(canvas, size, projection);
      _drawStoreFloor(canvas, size, projection);
    }

    if (isCalibrated && _hasOrigin && layout.isNotEmpty) {
      _drawShelves(canvas, projection);
    }

    if (isCalibrated && _hasOrigin && path.isNotEmpty && activeIndex < path.length) {
      _drawFloorPath(canvas, size, projection);
    }

    if (isCalibrated && _hasOrigin && isCameraActive) {
      ArParticleDrawer.draw(canvas, pulseValue, projection.project);
    }

    if (isCalibrated && _hasOrigin && hasChest && chestPos != null) {
      _drawChest(canvas, projection);
    }

    if (isCalibrated && _hasOrigin && hasObstacle && obstaclePos != null) {
      _drawObstacle(canvas, projection);
    }
  }

  // ── SÜPERMARKET TAVANI & LED AYDINLATMA ──────────────────────────────────
  void _drawStoreCeiling(Canvas canvas, Size size, ArCameraProjection projection) {
    final List<Color> ceilingColors = isDarkMode
        ? [const Color(0xFF0F172A), const Color(0xFF1E293B), const Color(0xFF283548)]
        : [const Color(0xFFE2E8F0), const Color(0xFFF1F5F9), const Color(0xFFF8FAFC)];

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, projection.horizonY),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(projection.centerX, 0),
          Offset(projection.centerX, projection.horizonY),
          ceilingColors,
          const [0.0, 0.55, 1.0],
        ),
    );

    // Ufuk noktasına uzanan tavan LED armatür şeritleri
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, projection.horizonY));
    const double ceilingZ = 2.05;
    for (final laneX in [-1.5, 0.0, 1.5]) {
      for (double depth = 0.8; depth <= 11.0; depth += 2.2) {
        final nearL = projection.project(laneX - 0.14, depth, ceilingZ);
        final nearR = projection.project(laneX + 0.14, depth, ceilingZ);
        final farR = projection.project(laneX + 0.14, depth + 1.1, ceilingZ);
        final farL = projection.project(laneX - 0.14, depth + 1.1, ceilingZ);
        if (nearL == null || nearR == null || farR == null || farL == null) continue;

        final double fade = ((12.0 - depth) / 12.0).clamp(0.15, 0.9);
        final quad = _makePath([nearL, nearR, farR, farL]);
        canvas.drawPath(
          quad,
          Paint()
            ..color = (isDarkMode ? const Color(0xFFE0F2FE) : Colors.white)
                .withValues(alpha: (isDarkMode ? 0.55 : 0.92) * fade),
        );
      }
    }
    canvas.restore();

    // Ufuk çizgisi derinlik sisi (süpermarket koridoru sonu)
    canvas.drawRect(
      Rect.fromLTWH(0, projection.horizonY - 24, size.width, 48),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(projection.centerX, projection.horizonY - 24),
          Offset(projection.centerX, projection.horizonY + 24),
          [
            Colors.transparent,
            (isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)).withValues(alpha: 0.75),
            Colors.transparent,
          ],
          const [0.0, 0.5, 1.0],
        ),
    );
  }

  // ── CİLALI SÜPERMARKET ZEMİNİ ────────────────────────────────────────────
  void _drawStoreFloor(Canvas canvas, Size size, ArCameraProjection projection) {
    final List<Color> floorColors = isDarkMode
        ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
        : [const Color(0xFFDDE3EA), const Color(0xFFF4F6F8)];

    canvas.drawRect(
      Rect.fromLTRB(0, projection.horizonY, size.width, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(projection.centerX, projection.horizonY),
          Offset(projection.centerX, size.height),
          floorColors,
        ),
    );

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, projection.horizonY, size.width, size.height));

    // Merkezde koridor ışık yansıması (cilalı zemin hissi)
    canvas.drawPath(
      Path()
        ..moveTo(projection.centerX - 18, projection.horizonY)
        ..lineTo(projection.centerX + 18, projection.horizonY)
        ..lineTo(projection.centerX + size.width * 0.34, size.height)
        ..lineTo(projection.centerX - size.width * 0.34, size.height)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(projection.centerX, projection.horizonY),
          Offset(projection.centerX, size.height),
          [
            Colors.white.withValues(alpha: isDarkMode ? 0.04 : 0.25),
            Colors.white.withValues(alpha: isDarkMode ? 0.01 : 0.06),
          ],
        ),
    );

    final tilePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Boyuna karo derz çizgileri
    for (double lx = -7; lx <= 7; lx += 1.0) {
      final seg = projection.projectClippedSegment(
        (x: lx, y: 0.2, z: 0.0),
        (x: lx, y: 18.0, z: 0.0),
      );
      if (seg == null) continue;
      tilePaint.color = (isDarkMode ? Colors.white : const Color(0xFF64748B))
          .withValues(alpha: lx.abs() < 0.01 ? 0.14 : 0.10);
      canvas.drawLine(seg.a, seg.b, tilePaint);
    }

    // Enine karo derz çizgileri
    for (int i = 1; i <= 24; i++) {
      final double depth = i * 0.7;
      final Offset? center = projection.project(0, depth, 0);
      if (center == null || center.dy > size.height + 2) continue;
      final double halfWidth = projection.widthAtDepth(depth, 8.0);
      final double alpha = (0.14 / (1 + depth * 0.22)).clamp(0.02, 0.14);
      tilePaint.color = (isDarkMode ? Colors.white : const Color(0xFF64748B)).withValues(alpha: alpha);
      canvas.drawLine(
        Offset(projection.centerX - halfWidth, center.dy),
        Offset(projection.centerX + halfWidth, center.dy),
        tilePaint,
      );
    }

    canvas.restore();
  }

  // ── GERÇEK VERİLİ 3D REYONLAR ────────────────────────────────────────────
  void _drawShelves(Canvas canvas, ArCameraProjection projection) {
    final int gridH = layout.length;
    final int gridW = layout[0].length;
    final Point<int>? targetPoint = path.isNotEmpty ? path.last : null;

    // Hücre -> gerçek ürün eşleşmesi
    final Map<String, Product> productByCell = {};
    for (final p in shelfProducts) {
      if (p.aisleX != null && p.aisleY != null) {
        productByCell.putIfAbsent('${p.aisleX}_${p.aisleY}', () => p);
      }
    }

    final visibleShelves = <({double lx, double ly, int gx, int gy, bool isTarget, Product? product})>[];

    for (int y = 0; y < gridH; y++) {
      for (int x = 0; x < gridW; x++) {
        if (layout[y][x] != 1) continue;

        final local = projection.toCamera(
          x.toDouble() - _effectiveX,
          y.toDouble() - _effectiveY,
        );

        // Ön kenarı hâlâ kameranın önündeyse (ly + 0.48 > 0.15) çiz -> kenardan geçerken kaybolmaz
        if (local.y + 0.48 <= 0.15 || local.y > 14.5) continue;
        if (local.x.abs() > max(local.y, 0.5) * 1.85 + 2.4) continue;

        final double testDepth = max(local.y, 0.35);
        final Offset? projectedCenter = projection.project(local.x, testDepth, 0);
        if (projectedCenter == null) continue;
        final double projectedHalfWidth = projection.widthAtDepth(testDepth, 0.8);
        if (projectedCenter.dx < -projectedHalfWidth - 60 ||
            projectedCenter.dx > projection.width + projectedHalfWidth + 60) {
          continue;
        }

        final bool isTarget = targetPoint != null &&
            (targetPoint.x - x).abs() <= 1 &&
            (targetPoint.y - y).abs() <= 1;

        Product? matched = productByCell['${x}_$y'];
        if (matched == null && targetPoint != null && isTarget) {
          matched = targetProduct;
        }
        visibleShelves.add((
          lx: local.x,
          ly: local.y,
          gx: x,
          gy: y,
          isTarget: isTarget,
          product: matched,
        ));
      }
    }

    // Painter's Algorithm: uzaktan yakına doğru çiz
    visibleShelves.sort((a, b) => b.ly.compareTo(a.ly));

    int? targetIndex;
    if (targetPoint != null) {
      double bestDistance = double.infinity;
      for (int i = 0; i < visibleShelves.length; i++) {
        final shelf = visibleShelves[i];
        if (!shelf.isTarget) continue;
        final double distance = sqrt(
          pow(shelf.gx - targetPoint.x, 2) + pow(shelf.gy - targetPoint.y, 2),
        );
        if (distance < bestDistance) {
          bestDistance = distance;
          targetIndex = i;
        }
      }
    }

    int shownBadges = 0;
    for (int i = 0; i < visibleShelves.length; i++) {
      final shelf = visibleShelves[i];
      final bool isTarget = i == targetIndex;
      final bool showBadge = !isTarget &&
          shownBadges < 3 &&
          shelf.ly > 1.5 &&
          shelf.ly < 8.5 &&
          (shelf.gx + shelf.gy) % 3 == 0;
      if (showBadge) shownBadges++;

      ArShelfDrawer.draw(
        canvas,
        shelf.lx,
        shelf.ly,
        projection.project,
        isTurkish,
        isTargetShelf: isTarget,
        shelfTitle: isTarget ? (targetLabel ?? shelf.product?.turkishCategory) : null,
        gridX: shelf.gx,
        gridY: shelf.gy,
        isCameraActive: isCameraActive,
        isDarkMode: isDarkMode,
        showAisleBadge: showBadge,
        shelfProduct: isTarget ? (targetProduct ?? shelf.product) : shelf.product,
        remainingDistanceMeters: isTarget ? remainingDistance : null,
      );
    }
  }

  // ── YUMUŞAK PERSPEKTİF ZEMİN ROTASI & AKICI OKLAR ────────────────────────
  void _drawFloorPath(Canvas canvas, Size size, ArCameraProjection projection) {
    final List<Point<int>> remaining = path.sublist(activeIndex);
    if (remaining.isEmpty) return;

    // 1. Sürekli kamera konumundan başlayan dünya uzayı rotası
    final worldPoints = <({double x, double y})>[];
    worldPoints.add((x: _effectiveX, y: _effectiveY));

    // İlk waypoint kullanıcıya çok yakınsa atla ki şerit geriye kıvrılmasın
    for (int i = 0; i < remaining.length; i++) {
      final pt = remaining[i];
      final dist = hypot(pt.x - _effectiveX, pt.y - _effectiveY);
      if (i == 0 && dist < 0.35 && remaining.length > 1) continue;
      worldPoints.add((x: pt.x.toDouble(), y: pt.y.toDouble()));
    }

    // 2. Köşeleri Chaikin alt-bölme ile yumuşat (keskin 90° kırılmaları önler)
    final smoothedWorld = _smoothWorldPath(worldPoints);

    // 3. Kamera uzayına çevir ve şeridi yamuk (trapezoid) perspektif segmentleriyle çiz
    final localPts = <({double x, double y})>[];
    for (final wp in smoothedWorld) {
      localPts.add(projection.toCamera(wp.x - _effectiveX, wp.y - _effectiveY));
    }

    _drawPerspectiveCarpetRibbon(canvas, size, localPts, projection);
    _drawFlowingChevrons(canvas, localPts, projection);
    _drawTargetFloorPortal(canvas, remaining.last, projection);
  }

  List<({double x, double y})> _smoothWorldPath(List<({double x, double y})> pts) {
    if (pts.length < 3) return pts;
    final smoothed = <({double x, double y})>[pts.first];
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      if (i > 0) {
        smoothed.add((
          x: p0.x * 0.75 + p1.x * 0.25,
          y: p0.y * 0.75 + p1.y * 0.25,
        ));
      }
      if (i < pts.length - 2) {
        smoothed.add((
          x: p0.x * 0.25 + p1.x * 0.75,
          y: p0.y * 0.25 + p1.y * 0.75,
        ));
      }
    }
    smoothed.add(pts.last);
    return smoothed;
  }

  void _drawPerspectiveCarpetRibbon(
    Canvas canvas,
    Size size,
    List<({double x, double y})> localPts,
    ArCameraProjection projection,
  ) {
    const double outerHalfWorld = 0.24;
    const double innerHalfWorld = 0.14;

    for (int i = 0; i < localPts.length - 1; i++) {
      final a = localPts[i];
      final b = localPts[i + 1];
      final double dx = b.x - a.x;
      final double dy = b.y - a.y;
      final double len = sqrt(dx * dx + dy * dy);
      if (len < 1e-4) continue;

      final double nx = -dy / len;
      final double ny = dx / len;

      _drawFloorQuad(
        canvas,
        projection,
        (x: a.x - nx * outerHalfWorld, y: a.y - ny * outerHalfWorld, z: 0.015),
        (x: a.x + nx * outerHalfWorld, y: a.y + ny * outerHalfWorld, z: 0.015),
        (x: b.x + nx * outerHalfWorld, y: b.y + ny * outerHalfWorld, z: 0.015),
        (x: b.x - nx * outerHalfWorld, y: b.y - ny * outerHalfWorld, z: 0.015),
        Paint()
          ..color = const Color(0xFF0D9488).withValues(alpha: 0.24)
          ..style = PaintingStyle.fill,
      );

      _drawFloorQuad(
        canvas,
        projection,
        (x: a.x - nx * innerHalfWorld, y: a.y - ny * innerHalfWorld, z: 0.02),
        (x: a.x + nx * innerHalfWorld, y: a.y + ny * innerHalfWorld, z: 0.02),
        (x: b.x + nx * innerHalfWorld, y: b.y + ny * innerHalfWorld, z: 0.02),
        (x: b.x - nx * innerHalfWorld, y: b.y - ny * innerHalfWorld, z: 0.02),
        Paint()
          ..color = const Color(0xFF14B8A6).withValues(alpha: 0.62)
          ..style = PaintingStyle.fill,
      );

      final centerSeg = projection.projectClippedSegment(
        (x: a.x, y: a.y, z: 0.025),
        (x: b.x, y: b.y, z: 0.025),
      );
      if (centerSeg != null) {
        canvas.drawLine(
          centerSeg.a,
          centerSeg.b,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.85)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _drawFloorQuad(
    Canvas canvas,
    ArCameraProjection projection,
    ({double x, double y, double z}) q1,
    ({double x, double y, double z}) q2,
    ({double x, double y, double z}) q3,
    ({double x, double y, double z}) q4,
    Paint paint,
  ) {
    final s12 = projection.projectClippedSegment(q1, q4);
    final s34 = projection.projectClippedSegment(q2, q3);
    if (s12 == null || s34 == null) return;
    canvas.drawPath(_makePath([s12.a, s34.a, s34.b, s12.b]), paint);
  }

  void _drawFlowingChevrons(
    Canvas canvas,
    List<({double x, double y})> localPts,
    ArCameraProjection projection,
  ) {
    for (int i = 0; i < localPts.length - 1; i++) {
      final a = localPts[i];
      final b = localPts[i + 1];
      final seg = projection.projectClippedSegment(
        (x: a.x, y: a.y, z: 0.03),
        (x: b.x, y: b.y, z: 0.03),
      );
      if (seg == null) continue;
      final double angle = atan2(seg.b.dy - seg.a.dy, seg.b.dx - seg.a.dx);

      for (double t = 0.15; t < 1.0; t += 0.45) {
        final double dynT = (t + pulseValue * 0.45) % 1.0;
        final double lx = a.x + (b.x - a.x) * dynT;
        final double ly = a.y + (b.y - a.y) * dynT;
        if (ly <= ArCameraProjection.nearClip + 0.15) continue;
        final Offset? pos = projection.project(lx, ly, 0.03);
        if (pos == null) continue;

        final double depthScale = (1.0 - ly / 14.0).clamp(0.25, 0.95);
        final double arrowSize = (projection.focalLength * 0.08 / max(ly, 0.4)).clamp(4.0, 14.0);

        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(angle);
        final chevron = Path()
          ..moveTo(-arrowSize * 0.75, -arrowSize * 0.65)
          ..lineTo(arrowSize * 0.75, 0)
          ..lineTo(-arrowSize * 0.75, arrowSize * 0.65)
          ..lineTo(-arrowSize * 0.25, 0)
          ..close();

        canvas.drawPath(
          chevron,
          Paint()..color = Colors.white.withValues(alpha: 0.92 * depthScale),
        );
        canvas.restore();
      }
    }
  }

  void _drawTargetFloorPortal(
    Canvas canvas,
    Point<int> targetPt,
    ArCameraProjection projection,
  ) {
    final targetLocal = projection.toCamera(
      targetPt.x.toDouble() - _effectiveX,
      targetPt.y.toDouble() - _effectiveY,
    );
    if (targetLocal.y <= 0.2) return;

    final Offset? ringCenter = projection.project(targetLocal.x, targetLocal.y, 0.02);
    final Offset? beamTop = projection.project(targetLocal.x, targetLocal.y, 1.5);
    if (ringCenter == null || beamTop == null) return;

    final double r = (projection.focalLength * 0.40 / targetLocal.y).clamp(10.0, 68.0);

    // Zemin nabız halkası
    canvas.drawOval(
      Rect.fromCenter(
        center: ringCenter,
        width: r * 2 * (1.1 + pulseValue * 0.22),
        height: r * 0.85 * (1.1 + pulseValue * 0.22),
      ),
      Paint()
        ..color = const Color(0xFF14B8A6).withValues(alpha: 0.28 * (1.0 - pulseValue * 0.5))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawOval(
      Rect.fromCenter(center: ringCenter, width: r * 1.9, height: r * 0.8),
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Hedefe yönlendiren hafif saydam AR ışık sütunu
    canvas.drawPath(
      Path()
        ..moveTo(ringCenter.dx - r * 0.52, ringCenter.dy)
        ..lineTo(ringCenter.dx + r * 0.52, ringCenter.dy)
        ..lineTo(beamTop.dx + r * 0.16, beamTop.dy)
        ..lineTo(beamTop.dx - r * 0.16, beamTop.dy)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          ringCenter,
          beamTop,
          [const Color(0xFF14B8A6).withValues(alpha: 0.42), Colors.transparent],
        ),
    );
  }

  // ── PROMOSYON KUTUSU & ENGEL KONİSİ ───────────────────────────────────────
  void _drawChest(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      chestPos!.x.toDouble() - _effectiveX,
      chestPos!.y.toDouble() - _effectiveY,
    );
    if (local.y <= 0.25) return;

    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(
      local.x,
      local.y,
      0.34 + sin(pulseValue * 2 * pi) * 0.04,
    );
    if (base == null || top == null) return;

    final double boxW = (projection.focalLength * 0.30 / local.y).clamp(18.0, 96.0);
    final double boxH = max(12.0, base.dy - top.dy);
    final Rect rect = Rect.fromLTRB(base.dx - boxW / 2, base.dy - boxH, base.dx + boxW / 2, base.dy);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(boxW * 0.16)),
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [const Color(0xFFFDE68A), const Color(0xFFF59E0B)],
        ),
    );
    canvas.drawCircle(rect.center, boxW * 0.14, Paint()..color = Colors.white);

    final tp = TextPainter(
      text: TextSpan(
        text: isTurkish ? '🎁 KUPON' : '🎁 COUPON',
        style: GoogleFonts.outfit(
          color: Colors.amber.shade700,
          fontSize: (boxW * 0.15).clamp(8.5, 13.0),
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(rect.center.dx - tp.width / 2, rect.top - tp.height - 4));
  }

  void _drawObstacle(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      obstaclePos!.x.toDouble() - _effectiveX,
      obstaclePos!.y.toDouble() - _effectiveY,
    );
    if (local.y <= 0.35) return;

    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(local.x, local.y, 0.88);
    if (base == null || top == null) return;

    final double coneW = (projection.focalLength * 0.24 / local.y).clamp(18.0, 68.0);
    final double coneH = max(24.0, base.dy - top.dy);

    // 1. Zemin temas gölgesi ve siyah kauçuk taban
    canvas.drawOval(
      Rect.fromCenter(
        center: base.translate(3, 2),
        width: coneW * 1.18,
        height: coneW * 0.34,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: base, width: coneW * 1.05, height: max(5.0, coneW * 0.20)),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF1E293B),
    );

    // 2. Dik duran 3B koni gövdesi (ışık + gölge hacmi)
    final double topR = coneW * 0.14;
    final double botR = coneW * 0.42;
    final double tipY = base.dy - coneH;
    final coneBody = Path()
      ..moveTo(base.dx - botR, base.dy - 2)
      ..lineTo(base.dx + botR, base.dy - 2)
      ..lineTo(base.dx + topR, tipY)
      ..lineTo(base.dx - topR, tipY)
      ..close();

    canvas.drawPath(
      coneBody,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(base.dx - botR, tipY),
          Offset(base.dx + botR, base.dy),
          [
            const Color(0xFFFB923C),
            const Color(0xFFF97316),
            const Color(0xFFC2410C),
          ],
          const [0.0, 0.55, 1.0],
        ),
    );

    // Üst yuvarlak kapak (3B silindirik his)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx, tipY),
        width: topR * 2,
        height: max(3.5, topR * 0.7),
      ),
      Paint()..color = const Color(0xFFFDBA74),
    );

    // 3. Çift reflektör şerit
    for (final ratio in [0.40, 0.68]) {
      final yBand = base.dy - coneH * ratio;
      final halfBand = ui.lerpDouble(botR, topR, ratio)!;
      final bandH = (coneH * 0.10).clamp(2.5, 9.0);
      final band = Path()
        ..moveTo(base.dx - halfBand, yBand + bandH * 0.5)
        ..lineTo(base.dx + halfBand, yBand + bandH * 0.5)
        ..lineTo(base.dx + halfBand * 0.90, yBand - bandH * 0.5)
        ..lineTo(base.dx - halfBand * 0.90, yBand - bandH * 0.5)
        ..close();
      canvas.drawPath(band, Paint()..color = Colors.white.withValues(alpha: 0.94));
    }
  }

  double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);

  Path _makePath(List<Offset> points) {
    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant ArPerspectivePainter old) {
    return old.isCalibrated != isCalibrated ||
        old.path != path ||
        old.activeIndex != activeIndex ||
        old.userPos != userPos ||
        old.userHeading != userHeading ||
        old.pulseValue != pulseValue ||
        old.layout != layout ||
        old.isMoving != isMoving ||
        old.isTurkish != isTurkish ||
        old.hasChest != hasChest ||
        old.chestPos != chestPos ||
        old.hasObstacle != hasObstacle ||
        old.obstaclePos != obstaclePos ||
        old.cameraX != cameraX ||
        old.cameraY != cameraY ||
        old.horizonOffset != horizonOffset ||
        old.targetLabel != targetLabel ||
        old.remainingDistance != remainingDistance ||
        old.targetProduct != targetProduct ||
        old.isCameraActive != isCameraActive ||
        old.isDarkMode != isDarkMode;
  }
}
