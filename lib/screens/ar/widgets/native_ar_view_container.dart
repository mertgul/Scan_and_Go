import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../providers/ar_navigation_provider.dart';
import '../../../providers/localization_provider.dart';
import 'ar_shelf_drawer.dart';
import 'ar_particle_drawer.dart';
import 'ar_camera_projection.dart';

/// Canlı kamera akışı veya fütüristik siber grid üzerinde çalışan,
/// gerçekçi 3D lazer zemin izi ve holografik yönlendirme sunan AR Görünümü.
class NativeArViewContainer extends StatefulWidget {
  final ArNavigationProvider arProvider;
  final LocalizationProvider loc;
  final AnimationController pulseController;

  const NativeArViewContainer({
    super.key,
    required this.arProvider,
    required this.loc,
    required this.pulseController,
  });

  @override
  State<NativeArViewContainer> createState() => _NativeArViewContainerState();
}

class _NativeArViewContainerState extends State<NativeArViewContainer> {
  MobileScannerController? _cameraController;
  bool _cameraAvailable = false;

  @override
  void initState() {
    super.initState();
    // Masaüstü veya kamera olmayan emülatörlerde çökmeyi önlemek için güvenli kontrol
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
          if (kDebugMode) print("AR Camera not available: $e");
          if (mounted) {
            setState(() => _cameraAvailable = false);
            widget.arProvider.onPlaneDetected(-1.32);
          }
        });
      } catch (e) {
        _cameraAvailable = false;
        widget.arProvider.onPlaneDetected(-1.32);
      }
    } else {
      // Windows / Desktop ortamında sessizce yüksek kaliteli simülasyona geç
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

  void _handleTap(TapUpDetails details, Size size) {
    final ar = widget.arProvider;
    if (!ar.isCalibrated || ar.userPosition == null) return;

    final loc = widget.loc;

    // Kullanıcı ekranda sandığa veya hedefe dokunduysa
    if (ar.hasChest && ar.chestPosition != null && !ar.chestClaimed) {
      // Sandık yakınlarında tıklama tespiti
      ar.claimChest();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc.translate('ar_chest_unlocked'),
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
    final arProvider = widget.arProvider;
    final loc = widget.loc;

    return GestureDetector(
      onTapUp: (details) => _handleTap(details, size),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Zemin Katmanı: Canlı Kamera VEYA Fütüristik Siber Uzay Arka Planı
          if (_cameraAvailable && _cameraController != null)
            MobileScanner(
              controller: _cameraController!,
              fit: BoxFit.cover,
              errorBuilder: (context, error, child) => _buildCyberSpaceBackground(size),
            )
          else
            _buildCyberSpaceBackground(size),

          // 2. Cyber Hologram Kontrast Filtresi (Hologramların net okunması için)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.60),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.70),
                ],
                stops: const [0.0, 0.4, 1.0],
              ),
            ),
          ),

          // 3. Fütüristik 3D Lazer Zemin İzi, Yön Oku Chevrons ve Hedef Sütunu
          AnimatedBuilder(
            animation: widget.pulseController,
            builder: (context, child) {
              return CustomPaint(
                size: size,
                painter: _AdvancedAr3DPainter(
                  isCalibrated: arProvider.isCalibrated,
                  path: arProvider.currentPath,
                  activeIndex: arProvider.activePathIndex,
                  userPos: arProvider.userPosition,
                  userHeading: arProvider.userHeading,
                  pulseValue: widget.pulseController.value,
                  layout: arProvider.layout,
                  isMoving: false,
                  isTurkish: loc.isTurkish,
                  hasChest: arProvider.hasChest,
                  chestPos: arProvider.chestPosition,
                  hasObstacle: arProvider.hasObstacle,
                  obstaclePos: arProvider.obstaclePosition,
                  targetLabel: arProvider.currentTargetLabel,
                  remainingDistance: arProvider.remainingDistance,
                  isCameraActive: _cameraAvailable,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Kamera açılamadığında gösterilen yüksek çözünürlüklü sci-fi uzay ızgarası
  Widget _buildCyberSpaceBackground(Size size) {
    return Container(
      color: const Color(0xFF020617), // Derin uzay siyahı
      child: Stack(
        children: [
          // Arka plan neon ışıltısı
          Positioned(
            top: size.height * 0.35,
            left: 0,
            right: 0,
            height: 180,
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.8,
                  colors: [
                    Colors.teal.shade900.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 3D Lazer Zemin İzi, Akıcı Chevrons, Reyonlar ve Hedef Portalı Çizen Motor
class _AdvancedAr3DPainter extends CustomPainter {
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
  final String? targetLabel;
  final double remainingDistance;
  final bool isCameraActive;

  _AdvancedAr3DPainter({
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
    this.targetLabel,
    required this.remainingDistance,
    required this.isCameraActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Canvas simülasyonuyla aynı kamera modeli kullanılır.
    final projection = ArCameraProjection(
      width: width,
      height: height,
      userPos: userPos,
      headingDegrees: userHeading,
    );

    // 1. Zemin derinlik ızgarası (yalnızca kamera yokken)
    if (!isCameraActive) {
      _drawFloorGrid(canvas, size, projection);
    }

    // 2. Ortam parçacıkları
    if (isCalibrated && userPos != null) {
      ArParticleDrawer.draw(canvas, pulseValue, projection.project);
    }

    // 3. Reyonlar
    if (isCalibrated && userPos != null && layout.isNotEmpty) {
      _drawShelves(canvas, projection);
    }

    // 4. Lazer zemin şeridi ve yön okları
    if (isCalibrated && userPos != null && path.isNotEmpty && activeIndex < path.length) {
      _drawLaserPathAndChevrons(canvas, size, projection);
    }

    // 5. Ödül sandığı
    if (isCalibrated && userPos != null && hasChest && chestPos != null) {
      _draw3DChest(canvas, projection);
    }

    // 6. Engel bariyeri
    if (isCalibrated && userPos != null && hasObstacle && obstaclePos != null) {
      _draw3DObstacleBarrier(canvas, projection);
    }
  }

  void _drawShelves(Canvas canvas, ArCameraProjection projection) {
    final int gridH = layout.length;
    final int gridW = layout[0].length;
    final Point<int>? targetPoint = path.isNotEmpty ? path.last : null;

    final visible = <({double lx, double ly, int gx, int gy, bool isTarget})>[];
    for (int y = 0; y < gridH; y++) {
      for (int x = 0; x < gridW; x++) {
        if (layout[y][x] != 1) continue;

        final local = projection.toCamera(
          (x - userPos!.x).toDouble(),
          (y - userPos!.y).toDouble(),
        );
        if (local.y <= 0.35 || local.y > 14.0) continue;
        if (local.x.abs() > local.y * 1.7 + 2.0) continue;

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
        visible.add((lx: local.x, ly: local.y, gx: x, gy: y, isTarget: isTarget));
      }
    }

    visible.sort((a, b) => b.ly.compareTo(a.ly));

    // Hedefe en yakın tek reyon hücresini vurgula.
    int? targetIndex;
    if (targetPoint != null) {
      double bestDistance = double.infinity;
      for (int i = 0; i < visible.length; i++) {
        final shelf = visible[i];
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

    for (int i = 0; i < visible.length; i++) {
      final shelf = visible[i];
      ArShelfDrawer.draw(
        canvas,
        shelf.lx,
        shelf.ly,
        projection.project,
        isTurkish,
        isTargetShelf: i == targetIndex,
        shelfTitle: targetLabel,
      );
    }
  }

  void _drawFloorGrid(Canvas canvas, Size size, ArCameraProjection projection) {
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, projection.horizonY, size.width, size.height));

    final gridPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Ufuktaki kaçış noktasına yaklaşan boyuna çizgiler.
    for (double lx = -8; lx <= 8; lx += 1.0) {
      final Offset? near = projection.project(lx, 0.65, 0);
      final Offset? far = projection.project(lx, 30, 0);
      if (near == null || far == null) continue;
      final bool isCenter = lx.abs() < 0.01;
      gridPaint.color = Colors.teal.shade700.withValues(alpha: isCenter ? 0.22 : 0.12);
      canvas.drawLine(far, near, gridPaint);
    }

    // Perspektifle sıklaşan enine zemin çizgileri.
    for (int i = 1; i <= 32; i++) {
      final double depth = i * 0.5;
      final Offset? center = projection.project(0, depth, 0);
      if (center == null || center.dy > size.height + 2) continue;
      final double halfWidth = projection.widthAtDepth(depth, 9.0);
      final double alpha = (0.18 / (1 + depth * 0.25)).clamp(0.03, 0.18);
      gridPaint.color = Colors.teal.shade700.withValues(alpha: alpha);
      canvas.drawLine(
        Offset(projection.centerX - halfWidth, center.dy),
        Offset(projection.centerX + halfWidth, center.dy),
        gridPaint,
      );
    }

    canvas.restore();
  }

  void _drawLaserPathAndChevrons(
    Canvas canvas,
    Size size,
    ArCameraProjection projection,
  ) {
    final List<Point<int>> remainingPath = path.sublist(activeIndex);
    if (remainingPath.isEmpty) return;

    final localPath = <({double x, double y})>[];
    for (final pt in remainingPath) {
      localPath.add(projection.toCamera(
        (pt.x - userPos!.x).toDouble(),
        (pt.y - userPos!.y).toDouble(),
      ));
    }

    // Yolu kullanıcının ayağına bağlayan yakın çapa.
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
      // Derinliğe göre incelen çok katmanlı neon şerit.
      for (int i = 0; i < screenPoints.length - 1; i++) {
        final a = screenPoints[i];
        final b = screenPoints[i + 1];
        final double depth = ((a.depth + b.depth) / 2).clamp(0.5, 40.0);
        final double w = (projection.focalLength * 0.18 / depth).clamp(3.0, 30.0);

        canvas.drawLine(
          a.p,
          b.p,
          Paint()
            ..color = Colors.tealAccent.withValues(alpha: 0.20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 2.2
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        canvas.drawLine(
          a.p,
          b.p,
          Paint()
            ..color = Colors.cyanAccent.withValues(alpha: 0.50)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.55
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          a.p,
          b.p,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.5, w * 0.18)
            ..strokeCap = StrokeCap.round,
        );
      }

      // Yolu takip eden animasyonlu 3D chevrons (>>>)
      for (int i = 0; i < localPath.length - 1; i++) {
        final a = localPath[i];
        final b = localPath[i + 1];

        final Offset? aScreen = projection.project(a.x, a.y, 0.03);
        final Offset? bScreen = projection.project(b.x, b.y, 0.03);
        if (aScreen == null || bScreen == null) continue;
        final double angle = atan2(bScreen.dy - aScreen.dy, bScreen.dx - aScreen.dx);

        for (double t = 0.2; t < 1.0; t += 0.34) {
          final double dynamicT = (t + pulseValue * 0.3) % 1.0;
          final double lx = a.x + (b.x - a.x) * dynamicT;
          final double ly = a.y + (b.y - a.y) * dynamicT;
          final Offset? pos = projection.project(lx, ly, 0.03);
          if (pos == null) continue;

          final double depthScale = (1.0 - ly / 14.0).clamp(0.2, 0.95);
          final double arrowSize = (projection.focalLength * 0.09 / max(ly, 0.3)).clamp(4.0, 16.0);

          canvas.save();
          canvas.translate(pos.dx, pos.dy);
          canvas.rotate(angle);

          final chevronPath = Path()
            ..moveTo(-arrowSize * 0.8, -arrowSize * 0.7)
            ..lineTo(arrowSize * 0.8, 0)
            ..lineTo(-arrowSize * 0.8, arrowSize * 0.7)
            ..lineTo(-arrowSize * 0.3, 0)
            ..close();

          canvas.drawPath(
            chevronPath,
            Paint()
              ..color = Colors.tealAccent.withValues(alpha: depthScale)
              ..style = PaintingStyle.fill,
          );
          canvas.drawPath(
            chevronPath,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );

          canvas.restore();
        }
      }
    }

    // Hedef reyonunda yükselen dikey hologram sütunu (Vertical Beacon)
    final Point<int> targetPt = remainingPath.last;
    final targetLocal = projection.toCamera(
      (targetPt.x - userPos!.x).toDouble(),
      (targetPt.y - userPos!.y).toDouble(),
    );
    if (targetLocal.y <= 0.2) return;

    final Offset? ringCenter = projection.project(targetLocal.x, targetLocal.y, 0.02);
    final Offset? beamTop = projection.project(targetLocal.x, targetLocal.y, 1.8);
    if (ringCenter == null || beamTop == null) return;

    final double portalRadius = (projection.focalLength * 0.5 / targetLocal.y).clamp(14.0, 80.0);

    // Zemin halkası perspektif gereği yatay bir elips olarak çizilir.
    canvas.drawOval(
      Rect.fromCenter(center: ringCenter, width: portalRadius * 2, height: portalRadius * 0.9),
      Paint()
        ..color = Colors.tealAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );

    // Nabız atan dış halka
    canvas.drawOval(
      Rect.fromCenter(
        center: ringCenter,
        width: portalRadius * 2 * (1.2 + pulseValue * 0.4),
        height: portalRadius * 0.9 * (1.2 + pulseValue * 0.4),
      ),
      Paint()
        ..color = Colors.tealAccent.withValues(alpha: (0.35 - pulseValue * 0.25).clamp(0.0, 0.4))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Göğe yükselen dikey lazer huzmesi (Light Beacon)
    final beamPath = Path()
      ..moveTo(ringCenter.dx - portalRadius * 0.6, ringCenter.dy)
      ..lineTo(ringCenter.dx + portalRadius * 0.6, ringCenter.dy)
      ..lineTo(beamTop.dx + portalRadius * 0.22, beamTop.dy)
      ..lineTo(beamTop.dx - portalRadius * 0.22, beamTop.dy)
      ..close();

    canvas.drawPath(
      beamPath,
      Paint()
        ..shader = ui.Gradient.linear(
          ringCenter,
          beamTop,
          [
            Colors.tealAccent.withValues(alpha: 0.65),
            Colors.tealAccent.withValues(alpha: 0.0),
          ],
        )
        ..style = PaintingStyle.fill,
    );

    // Havada asılı duran fütüristik reyon hedef tabelası
    final Offset? crownPos = projection.project(
      targetLocal.x,
      targetLocal.y,
      1.8 + sin(pulseValue * 2 * pi) * 0.08,
    );
    if (crownPos != null) {
      final double scale = (portalRadius / 42.0).clamp(0.5, 1.4);
      _drawHolographicPin(
        canvas,
        crownPos,
        targetLabel ?? (isTurkish ? "HEDEF REYON" : "GOAL"),
        scale: scale,
      );
    }
  }

  void _drawHolographicPin(Canvas canvas, Offset pos, String label, {double scale = 1.0}) {
    // Dönen elmas rozeti
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(pulseValue * 2 * pi);

    final double diamond = 18.0 * scale;
    final diamondRect = Rect.fromCenter(center: Offset.zero, width: diamond, height: diamond);
    canvas.drawRect(
      diamondRect,
      Paint()
        ..color = Colors.tealAccent
        ..style = PaintingStyle.fill,
    );
    canvas.drawRect(
      diamondRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.restore();

    // Reyon adı ve kalan mesafe kartı
    final pillText = "$label (${remainingDistance.toStringAsFixed(1)}m)";
    final double fontSize = (12.0 * scale).clamp(9.0, 15.0);
    final double cardOffset = 26.0 * scale;
    final double cardHeight = 26.0 * scale;

    final textPainter = TextPainter(
      text: TextSpan(
        text: pillText,
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          shadows: [const Shadow(color: Colors.black, blurRadius: 8)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final cardRect = Rect.fromCenter(
      center: Offset(pos.dx, pos.dy - cardOffset),
      width: textPainter.width + 20 * scale,
      height: cardHeight,
    );

    // Glassmorphic kart arka planı
    canvas.drawRRect(
      RRect.fromRectAndRadius(cardRect, Radius.circular(13 * scale)),
      Paint()
        ..color = const Color(0xEB0F172A)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(cardRect, Radius.circular(13 * scale)),
      Paint()
        ..color = Colors.tealAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    textPainter.paint(
      canvas,
      Offset(pos.dx - textPainter.width / 2, pos.dy - cardOffset - textPainter.height / 2),
    );
  }

  void _draw3DChest(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      (chestPos!.x - userPos!.x).toDouble(),
      (chestPos!.y - userPos!.y).toDouble(),
    );
    if (local.y <= 0.25) return;

    // Taban ve üst noktasından üretilen, zemine oturan dikdörtgen.
    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(
      local.x,
      local.y,
      0.38 + sin(pulseValue * 2 * pi) * 0.05,
    );
    if (base == null || top == null) return;

    final double boxWidth = (projection.focalLength * 0.36 / local.y).clamp(22.0, 120.0);
    final double boxHeight = max(12.0, base.dy - top.dy);
    final Rect rect = Rect.fromLTRB(
      base.dx - boxWidth / 2,
      base.dy - boxHeight,
      base.dx + boxWidth / 2,
      base.dy,
    );

    // Altın parçacık aurası
    canvas.drawRect(
      rect.inflate(8.0 * (1.0 + 0.2 * sin(pulseValue * 2 * pi))),
      Paint()
        ..color = Colors.amber.withValues(alpha: 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    final bodyPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [Colors.amber.shade300, Colors.amber.shade700, Colors.amber.shade900],
        [0.0, 0.55, 1.0],
      );
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(boxWidth * 0.18)), bodyPaint);

    // Sandık tokası
    canvas.drawCircle(
      rect.center,
      boxWidth * 0.14,
      Paint()..color = Colors.white,
    );

    final chestText = TextPainter(
      text: TextSpan(
        text: isTurkish ? '🎁 %15 İNDİRİM (DOKUN)' : '🎁 15% OFF (TAP)',
        style: GoogleFonts.outfit(
          color: Colors.amber.shade200,
          fontSize: (boxWidth * 0.14).clamp(9.0, 15.0),
          fontWeight: FontWeight.bold,
          shadows: [const Shadow(color: Colors.black, blurRadius: 6)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    chestText.paint(
      canvas,
      Offset(rect.center.dx - chestText.width / 2, rect.top - chestText.height - 4),
    );
  }

  void _draw3DObstacleBarrier(Canvas canvas, ArCameraProjection projection) {
    final local = projection.toCamera(
      (obstaclePos!.x - userPos!.x).toDouble(),
      (obstaclePos!.y - userPos!.y).toDouble(),
    );
    if (local.y <= 0.25) return;

    final Offset? base = projection.project(local.x, local.y, 0);
    final Offset? top = projection.project(local.x, local.y, 0.7);
    if (base == null || top == null) return;

    final double boxWidth = (projection.focalLength * 0.55 / local.y).clamp(28.0, 170.0);
    final double boxHeight = max(16.0, base.dy - top.dy);
    final Rect rect = Rect.fromLTRB(
      base.dx - boxWidth / 2,
      base.dy - boxHeight,
      base.dx + boxWidth / 2,
      base.dy,
    );

    // Lazer uyarı ışıltısı
    canvas.drawRect(
      rect.inflate(8.0),
      Paint()
        ..color = Colors.redAccent.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final barrierPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topLeft,
        rect.bottomRight,
        [Colors.red.shade800, Colors.black, Colors.orange.shade700],
        [0.0, 0.5, 1.0],
      );
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(boxWidth * 0.12)), barrierPaint);

    final warningText = TextPainter(
      text: TextSpan(
        text: isTurkish ? '⚠️ ENGEL' : '⚠️ OBSTACLE',
        style: GoogleFonts.outfit(
          color: Colors.redAccent,
          fontSize: (boxWidth * 0.12).clamp(9.0, 15.0),
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    warningText.paint(
      canvas,
      Offset(rect.center.dx - warningText.width / 2, rect.top - warningText.height - 4),
    );
  }

  @override
  bool shouldRepaint(covariant _AdvancedAr3DPainter oldDelegate) {
    return oldDelegate.isCalibrated != isCalibrated ||
        oldDelegate.path != path ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.userPos != userPos ||
        oldDelegate.userHeading != userHeading ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.layout != layout ||
        oldDelegate.isMoving != isMoving ||
        oldDelegate.isTurkish != isTurkish ||
        oldDelegate.hasChest != hasChest ||
        oldDelegate.chestPos != chestPos ||
        oldDelegate.hasObstacle != hasObstacle ||
        oldDelegate.obstaclePos != obstaclePos ||
        oldDelegate.targetLabel != targetLabel ||
        oldDelegate.remainingDistance != remainingDistance ||
        oldDelegate.isCameraActive != isCameraActive;
  }
}
