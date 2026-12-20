import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'ar_camera_projection.dart';
import 'ar_particle_drawer.dart';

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
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;
    final double bobbing = (isCalibrated && isMoving) ? sin(pulseValue * 2 * pi) * 4.0 : 0.0;
    final double horizonY = height * 0.42 + bobbing;

    // Tek bir kamera modeli kullanılır; zemin, reyon, yol ve nesneler aynı
    // perspektifi paylaşır. Böylece hiçbir katman diğerinden kopuk görünmez.
    final projection = ArCameraProjection(
      width: width,
      height: height,
      userPos: userPos,
      headingDegrees: userHeading,
      horizonY: horizonY,
    );

    _drawSkyBackground(canvas, size, horizonY, projection.centerX);
    _drawFloor(canvas, size, projection);

    if (isCalibrated && userPos != null) {
      ArParticleDrawer.draw(canvas, pulseValue, projection.project);
    }

    if (isCalibrated && userPos != null && layout.isNotEmpty) {
      _drawShelves(canvas, projection);
    }

    if (isCalibrated && userPos != null && path.isNotEmpty && activeIndex < path.length) {
      _drawFloorPath(canvas, size, projection);
    }

    if (isCalibrated && userPos != null && hasChest && chestPos != null) {
      _drawChest(canvas, projection);
    }

    if (isCalibrated && userPos != null && hasObstacle && obstaclePos != null) {
      _drawObstacle(canvas, projection);
    }
  }

  // ── GÖKYÜZÜ / ARKA PLAN ────────────────────────────────────────────────────
  void _drawSkyBackground(Canvas canvas, Size size, double horizonY, double centerX) {
    final skyPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(centerX, 0),
        Offset(centerX, horizonY),
        [
          const Color(0xFF000814),
          const Color(0xFF001233),
          const Color(0xFF023E8A).withValues(alpha: 0.5),
        ],
        [0.0, 0.6, 1.0],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, horizonY), skyPaint);

    final horizonPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, horizonY),
        Offset(size.width, horizonY),
        [
          Colors.transparent,
          Colors.tealAccent.withValues(alpha: 0.6),
          Colors.cyanAccent.withValues(alpha: 0.8),
          Colors.tealAccent.withValues(alpha: 0.6),
          Colors.transparent,
        ],
        [0.0, 0.2, 0.5, 0.8, 1.0],
      )
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY), horizonPaint);
  }

  // ── ZEMİN PERSPEKTİF IZGARASI ──────────────────────────────────────────────
  void _drawFloor(Canvas canvas, Size size, ArCameraProjection projection) {
    final floorPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(projection.centerX, projection.horizonY),
        Offset(projection.centerX, size.height),
        [
          const Color(0xFF001233).withValues(alpha: 0.85),
          const Color(0xFF000814),
        ],
      );
    canvas.drawRect(
      Rect.fromLTRB(0, projection.horizonY, size.width, size.height),
      floorPaint,
    );

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, projection.horizonY, size.width, size.height));

    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    // Kameraya göre sabit yanal ofsetlerde uzanan boyuna çizgiler.
    // Hepsi ufuktaki aynı kaçış noktasına yaklaşır.
    for (double lx = -8; lx <= 8; lx += 1.0) {
      final Offset? near = projection.project(lx, 0.65, 0);
      final Offset? far = projection.project(lx, 30, 0);
      if (near == null || far == null) continue;
      final bool isCenter = lx.abs() < 0.01;
      gridPaint.color = Colors.tealAccent.withValues(alpha: isCenter ? 0.20 : 0.10);
      canvas.drawLine(far, near, gridPaint);
    }

    // Zeminde eşit aralıklı enine çizgiler. Perspektif nedeniyle ufka
    // yaklaştıkça sıklaşır, yakında seyrekleşir.
    for (int i = 1; i <= 32; i++) {
      final double depth = i * 0.5;
      final Offset? center = projection.project(0, depth, 0);
      if (center == null || center.dy > size.height + 2) continue;
      final double halfWidth = projection.widthAtDepth(depth, 9.0);
      final double alpha = (0.18 / (1 + depth * 0.25)).clamp(0.03, 0.18);
      gridPaint.color = Colors.teal.withValues(alpha: alpha);
      canvas.drawLine(
        Offset(projection.centerX - halfWidth, center.dy),
        Offset(projection.centerX + halfWidth, center.dy),
        gridPaint,
      );
    }

    canvas.restore();

    // Yol koridoru boyunca hafif ışıma.
    canvas.drawRect(
      Rect.fromLTRB(0, projection.horizonY, size.width, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(projection.centerX, projection.horizonY),
          Offset(projection.centerX, size.height),
          [
            Colors.teal.withValues(alpha: 0.06 + pulseValue * 0.04),
            Colors.transparent,
          ],
        ),
    );
  }

  // ── 3D REYONLAR ────────────────────────────────────────────────────────────
  void _drawShelves(Canvas canvas, ArCameraProjection projection) {
    final int gridH = layout.length;
    final int gridW = layout[0].length;
    final Point<int>? targetPoint = path.isNotEmpty ? path.last : null;

    final visibleShelves = <({double lx, double ly, int gx, int gy, bool isTarget})>[];

    for (int y = 0; y < gridH; y++) {
      for (int x = 0; x < gridW; x++) {
        if (layout[y][x] != 1) continue;

        final local = projection.toCamera(
          (x - userPos!.x).toDouble(),
          (y - userPos!.y).toDouble(),
        );

        // Kameranın arkasındaki ve çok uzaktaki reyonları çizme.
        if (local.y <= 0.35 || local.y > 14.0) continue;
        // Görüş konisinin oldukça dışında kalanları da ele.
        if (local.x.abs() > local.y * 1.7 + 2.0) continue;

        // Ekranın tamamen dışında kalan reyonları çizmeye gerek yok.
        final Offset? projectedCenter = projection.project(local.x, local.y, 0);
        if (projectedCenter == null) continue;
        final double projectedHalfWidth = projection.widthAtDepth(local.y, 0.6);
        if (projectedCenter.dx < -projectedHalfWidth ||
            projectedCenter.dx > projection.width + projectedHalfWidth) {
          continue;
        }

        final bool isTarget = targetPoint != null &&
            (targetPoint.x - x).abs() <= 1 &&
            (targetPoint.y - y).abs() <= 1;
        visibleShelves.add((lx: local.x, ly: local.y, gx: x, gy: y, isTarget: isTarget));
      }
    }

    // Ressam algoritması: önce uzak reyonlar, sonra yakın reyonlar.
    visibleShelves.sort((a, b) => b.ly.compareTo(a.ly));

    // Hedefe en yakın tek bir reyon hücresini hedef olarak işaretle.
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

    int? nearestNonTargetIndex;
    for (int i = visibleShelves.length - 1; i >= 0; i--) {
      if (i == targetIndex) continue;
      nearestNonTargetIndex = i;
      break;
    }

    for (int i = 0; i < visibleShelves.length; i++) {
      final shelf = visibleShelves[i];
      final bool isTarget = i == targetIndex;
      _drawShelf3D(
        canvas,
        shelf.lx,
        shelf.ly,
        projection,
        isTarget,
        showLabel: isTarget || i == nearestNonTargetIndex,
      );
    }
  }

  void _drawShelf3D(
    Canvas canvas,
    double lx,
    double ly,
    ArCameraProjection projection,
    bool isTarget, {
    required bool showLabel,
  }) {
    const double hw = 0.5; // yarım genişlik / derinlik
    const double zBot = 0.0;
    const double zTop = 0.72;

    final Offset? p1 = projection.project(lx - hw, ly - hw, zBot);
    final Offset? p2 = projection.project(lx + hw, ly - hw, zBot);
    final Offset? p3 = projection.project(lx + hw, ly + hw, zBot);
    final Offset? p4 = projection.project(lx - hw, ly + hw, zBot);
    final Offset? p5 = projection.project(lx - hw, ly - hw, zTop);
    final Offset? p6 = projection.project(lx + hw, ly - hw, zTop);
    final Offset? p7 = projection.project(lx + hw, ly + hw, zTop);
    final Offset? p8 = projection.project(lx - hw, ly + hw, zTop);

    if ([p1, p2, p3, p4, p5, p6, p7, p8].any((p) => p == null)) return;

    final Offset np1 = p1!, np2 = p2!, np3 = p3!, np4 = p4!;
    final Offset np5 = p5!, np6 = p6!, np7 = p7!, np8 = p8!;

    final double alpha = ((14.0 - ly) / 14.0).clamp(0.25, 0.95);
    final Color baseColor = isTarget ? const Color(0xFF0F766E) : const Color(0xFF1E293B);
    final Color topColor = isTarget ? const Color(0xFF14B8A6) : const Color(0xFF334155);
    final Color edgeColor = isTarget ? Colors.tealAccent : Colors.blueGrey;

    // Yalnızca kameraya bakan yüzler çizilir; arka yüzlerin üst üste
    // binmesi reyonları bulanık bir lekeye dönüştürüyordu.
    final faces = <Path>[_makePath([np1, np2, np6, np5])]; // ön yüz
    if (lx <= 0) faces.add(_makePath([np2, np3, np7, np6])); // sağ yüz
    if (lx >= 0) faces.add(_makePath([np1, np4, np8, np5])); // sol yüz

    for (final face in faces) {
      canvas.drawPath(
        face,
        Paint()
          ..color = baseColor.withValues(alpha: alpha * (isTarget ? 0.7 : 0.45))
          ..style = PaintingStyle.fill,
      );
    }

    // Üst yüz (daha parlak)
    final topFace = _makePath([np5, np6, np7, np8]);
    canvas.drawPath(
      topFace,
      Paint()
        ..color = topColor.withValues(alpha: alpha * (isTarget ? 0.9 : 0.5))
        ..style = PaintingStyle.fill,
    );

    if (isTarget) {
      canvas.drawPath(
        _makePath([np1, np2, np6, np5]),
        Paint()
          ..color = Colors.tealAccent.withValues(alpha: 0.08 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
          ..style = PaintingStyle.fill,
      );
    }

    final edgePaint = Paint()
      ..color = edgeColor.withValues(alpha: isTarget ? 0.85 * alpha : 0.3 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isTarget ? 1.5 : 0.7;

    for (final face in faces) {
      canvas.drawPath(face, edgePaint);
    }
    canvas.drawPath(topFace, edgePaint);

    // ── HAVADA ASILI TABELA ─────────────────────────────────────────────────
    if (showLabel && ly > 0.5 && ly < 10.0) {
      final Offset? billboard = projection.project(lx, ly, zTop + 0.55);
      if (billboard != null) {
        final double textScale = projection.textScaleAtDepth(ly);
        final String title = isTarget
            ? (isTurkish ? '📍 HEDEF REYON' : '📍 TARGET AISLE')
            : (isTurkish ? 'REYON' : 'AISLE');

        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: title,
            style: GoogleFonts.outfit(
              color: isTarget ? Colors.white : Colors.tealAccent.shade100,
              fontSize: 10.0 * textScale,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final double bgW = tp.width + 12 * textScale;
        final double bgH = tp.height + 6 * textScale;
        final Rect bgRect = Rect.fromCenter(center: billboard, width: bgW, height: bgH);

        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, Radius.circular(5 * textScale)),
          Paint()
            ..color = (isTarget ? const Color(0xFF0F766E) : const Color(0xFF0F172A))
                .withValues(alpha: isTarget ? 0.95 : 0.72 * alpha),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, Radius.circular(5 * textScale)),
          Paint()
            ..color = (isTarget ? Colors.tealAccent : Colors.teal).withValues(alpha: isTarget ? 0.9 : 0.45 * alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        tp.paint(canvas, Offset(billboard.dx - tp.width / 2, billboard.dy - tp.height / 2));
      }
    }
  }

  Path _makePath(List<Offset> points) {
    final path = Path();
    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    return path;
  }

  // ── ZEMİN YOLU ─────────────────────────────────────────────────────────────
  void _drawFloorPath(Canvas canvas, Size size, ArCameraProjection projection) {
    final List<Point<int>> remaining = path.sublist(activeIndex);
    if (remaining.isEmpty) return;

    final localPath = <({double x, double y})>[];
    for (final pt in remaining) {
      localPath.add(projection.toCamera(
        (pt.x - userPos!.x).toDouble(),
        (pt.y - userPos!.y).toDouble(),
      ));
    }

    // Yolu kullanıcının ayağına bağlayan yakın çapa. Aksi halde şerit
    // ekranın ortasında havada başlıyormuş gibi görünüyordu.
    final List<({Offset p, double depth})> screenPoints = [];
    final Offset? nearAnchor = projection.project(0, 0.72, 0.02);
    if (nearAnchor != null) {
      screenPoints.add((p: nearAnchor, depth: 0.72));
    }

    for (final local in localPath) {
      final Offset? p = projection.project(local.x, local.y, 0.02);
      if (p == null) continue;
      if (p.dy < projection.horizonY - 80 || p.dy > size.height + 120) continue;
      screenPoints.add((p: p, depth: local.y));
    }

    if (screenPoints.length > 1) {
      _drawPathRibbon(canvas, screenPoints, projection);
      _drawChevrons(canvas, localPath, projection);
    }

    // ── HEDEF PORTALI ────────────────────────────────────────────────────────
    final Point<int> targetPt = remaining.last;
    final targetLocal = projection.toCamera(
      (targetPt.x - userPos!.x).toDouble(),
      (targetPt.y - userPos!.y).toDouble(),
    );
    if (targetLocal.y <= 0.2) return;

    final Offset? ringCenter = projection.project(targetLocal.x, targetLocal.y, 0.02);
    final Offset? beamTop = projection.project(targetLocal.x, targetLocal.y, 1.6);
    if (ringCenter == null || beamTop == null) return;

    final double r = (projection.focalLength * 0.42 / targetLocal.y).clamp(10.0, 70.0);

    // Zemin halkası perspektif gereği yatay bir elips olarak çizilir.
    canvas.drawOval(
      Rect.fromCenter(
        center: ringCenter,
        width: r * 2 * (1.15 + pulseValue * 0.2),
        height: r * 0.9 * (1.15 + pulseValue * 0.2),
      ),
      Paint()
        ..color = Colors.teal.withValues(alpha: 0.12 + pulseValue * 0.1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawOval(
      Rect.fromCenter(center: ringCenter, width: r * 2, height: r * 0.9),
      Paint()
        ..color = Colors.tealAccent.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Yukarı yükselen ışın
    canvas.drawPath(
      Path()
        ..moveTo(ringCenter.dx - r * 0.6, ringCenter.dy)
        ..lineTo(ringCenter.dx + r * 0.6, ringCenter.dy)
        ..lineTo(beamTop.dx + r * 0.22, beamTop.dy)
        ..lineTo(beamTop.dx - r * 0.22, beamTop.dy)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          ringCenter,
          beamTop,
          [Colors.teal.withValues(alpha: 0.55), Colors.transparent],
        )
        ..style = PaintingStyle.fill,
    );

    final Offset? crownPos = projection.project(
      targetLocal.x,
      targetLocal.y,
      1.85 + sin(pulseValue * 2 * pi) * 0.08,
    );
    if (crownPos == null) return;

    final double diamond = (r * 0.28).clamp(5.0, 14.0);
    canvas.save();
    canvas.translate(crownPos.dx, crownPos.dy);
    canvas.rotate(pulseValue * 2 * pi);
    final Rect d = Rect.fromCenter(center: Offset.zero, width: diamond, height: diamond);
    canvas.drawRect(d, Paint()..color = Colors.teal.shade300);
    canvas.drawRect(
      d,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.rotate(pi / 4);
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: diamond * 0.38, height: diamond * 0.38),
      Paint()..color = Colors.white,
    );
    canvas.restore();

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: isTurkish ? 'HEDEF' : 'GOAL',
        style: TextStyle(
          color: Colors.white,
          fontSize: (r * 0.22).clamp(8.0, 13.0),
          fontWeight: FontWeight.bold,
          letterSpacing: 2.0,
          shadows: [Shadow(color: Colors.teal.shade400, blurRadius: 10)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(crownPos.dx - tp.width / 2, crownPos.dy - diamond - tp.height - 4));
  }

  void _drawPathRibbon(
    Canvas canvas,
    List<({Offset p, double depth})> points,
    ArCameraProjection projection,
  ) {
    for (int i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final double depth = ((a.depth + b.depth) / 2).clamp(0.5, 40.0);
      final double w = (projection.focalLength * 0.18 / depth).clamp(3.0, 30.0);

      canvas.drawLine(
        a.p,
        b.p,
        Paint()
          ..color = Colors.tealAccent.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 2.2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawLine(
        a.p,
        b.p,
        Paint()
          ..color = Colors.cyanAccent.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.55
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        a.p,
        b.p,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, w * 0.18)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawChevrons(
    Canvas canvas,
    List<({double x, double y})> localPath,
    ArCameraProjection projection,
  ) {
    for (int i = 0; i < localPath.length - 1; i++) {
      final a = localPath[i];
      final b = localPath[i + 1];

      final Offset? aScreen = projection.project(a.x, a.y, 0.03);
      final Offset? bScreen = projection.project(b.x, b.y, 0.03);
      if (aScreen == null || bScreen == null) continue;
      final double angle = atan2(bScreen.dy - aScreen.dy, bScreen.dx - aScreen.dx);

      for (double t = 0.2; t < 1.0; t += 0.34) {
        final double dynT = (t + pulseValue * 0.3) % 1.0;
        final double lx = a.x + (b.x - a.x) * dynT;
        final double ly = a.y + (b.y - a.y) * dynT;
        final Offset? pos = projection.project(lx, ly, 0.03);
        if (pos == null) continue;

        final double depthScale = (1.0 - ly / 14.0).clamp(0.2, 0.95);
        final double arrowSize = (projection.focalLength * 0.09 / max(ly, 0.3)).clamp(4.0, 16.0);

        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(angle);

        final chevron = Path()
          ..moveTo(-arrowSize * 0.8, -arrowSize * 0.7)
          ..lineTo(arrowSize * 0.8, 0)
          ..lineTo(-arrowSize * 0.8, arrowSize * 0.7)
          ..lineTo(-arrowSize * 0.25, 0)
          ..close();

        canvas.drawPath(
          chevron,
          Paint()
            ..color = Colors.tealAccent.withValues(alpha: depthScale)
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(
          chevron,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        canvas.restore();
      }
    }
  }

  // ── SANDIK ─────────────────────────────────────────────────────────────────
  void _drawChest(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      (chestPos!.x - userPos!.x).toDouble(),
      (chestPos!.y - userPos!.y).toDouble(),
    );
    if (local.y <= 0.25) return;

    // Sandığı ekran dikdörtgeni olarak havada değil, zemine basacak şekilde
    // taban ve üst noktalarının projeksiyonundan üretiyoruz.
    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(
      local.x,
      local.y,
      0.38 + sin(pulseValue * 2 * pi) * 0.05,
    );
    if (base == null || top == null) return;

    final double boxW = (projection.focalLength * 0.36 / local.y).clamp(20.0, 120.0);
    final double boxH = max(12.0, base.dy - top.dy);
    final Rect rect = Rect.fromLTRB(
      base.dx - boxW / 2,
      base.dy - boxH,
      base.dx + boxW / 2,
      base.dy,
    );

    canvas.drawRect(
      rect.inflate(9.0 + 3.0 * sin(pulseValue * 2 * pi)),
      Paint()
        ..color = Colors.amber.withValues(alpha: 0.2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(boxW * 0.12)),
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [Colors.amber.shade200, Colors.amber.shade700, Colors.amber.shade900],
          [0.0, 0.55, 1.0],
        ),
    );
    canvas.drawCircle(rect.center, boxW * 0.14, Paint()..color = Colors.white);

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: isTurkish ? '🎁 AR KUTUSU' : '🎁 AR CHEST',
        style: GoogleFonts.outfit(
          color: Colors.amber.shade200,
          fontSize: (boxW * 0.14).clamp(8.0, 14.0),
          fontWeight: FontWeight.bold,
          shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(rect.center.dx - tp.width / 2, rect.top - tp.height - 4));
  }

  // ── ENGEL ──────────────────────────────────────────────────────────────────
  void _drawObstacle(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      (obstaclePos!.x - userPos!.x).toDouble(),
      (obstaclePos!.y - userPos!.y).toDouble(),
    );
    if (local.y <= 0.25) return;

    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(local.x, local.y, 0.7);
    if (base == null || top == null) return;

    final double boxW = (projection.focalLength * 0.55 / local.y).clamp(28.0, 170.0);
    final double boxH = max(16.0, base.dy - top.dy);
    final Rect rect = Rect.fromLTRB(
      base.dx - boxW / 2,
      base.dy - boxH,
      base.dx + boxW / 2,
      base.dy,
    );

    canvas.drawRect(
      rect.inflate(7.0 + 2.0 * pulseValue),
      Paint()
        ..color = Colors.red.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(boxW * 0.1)),
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          [Colors.orange.shade700, Colors.black, Colors.orange.shade700, Colors.black],
          [0.0, 0.35, 0.7, 1.0],
        ),
    );

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: isTurkish ? '⚠️ DİKKAT' : '⚠️ CAUTION',
        style: GoogleFonts.outfit(
          color: Colors.red.shade400,
          fontSize: (boxW * 0.12).clamp(9.0, 15.0),
          fontWeight: FontWeight.bold,
          shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(rect.center.dx - tp.width / 2, rect.top - tp.height - 4));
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
        old.obstaclePos != obstaclePos;
  }
}
