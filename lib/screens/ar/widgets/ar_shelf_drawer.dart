import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/product.dart';
import 'ar_camera_projection.dart';

/// Mağaza içi çok katlı süpermarket reyonlarını (gondol raflar, ürün siluetleri,
/// fiyat şeritleri ve gerçek ürün tabelaları) perspektife uygun çizer.
class ArShelfDrawer {
  static const List<Color> _packagePalette = [
    Color(0xFFEF4444), // domates sosu / paket
    Color(0xFF22C55E), // taze manav / yeşil
    Color(0xFF3B82F6), // süt / su mavi
    Color(0xFFF59E0B), // tahıl / bisküvi sarı
    Color(0xFF8B5CF6), // kişisel bakım mor
    Color(0xFFEC4899), // atıştırmalık pembe
    Color(0xFF14B8A6), // temizlik turkuaz
  ];

  /// Eski çağrılarla tam uyumlu statik giriş noktası.
  static void draw(
    Canvas canvas,
    double lx,
    double ly,
    Offset? Function(double, double, double) project,
    bool isTurkish, {
    bool isTargetShelf = false,
    String? shelfTitle,
    int gridX = 0,
    int gridY = 0,
    bool isCameraActive = false,
    bool isDarkMode = false,
    bool showAisleBadge = false,
    Product? shelfProduct,
    double? remainingDistanceMeters,
  }) {
    const double halfSize = 0.48;
    const double minNearY = ArCameraProjection.nearClip + 0.04;
    final double farY = ly + halfSize;
    if (farY <= minNearY) return;

    // Kamera reyona yaklaştıkça ön kenar nearClip'e kırpılır; böylece reyon
    // yanınızdan geçerken aniden kaybolmaz.
    final double nearY = max(ly - halfSize, minNearY);
    const double zBottom = 0.0;
    const double zTop = 1.44;

    final p1 = project(lx - halfSize, nearY, zBottom);
    final p2 = project(lx + halfSize, nearY, zBottom);
    final p3 = project(lx + halfSize, farY, zBottom);
    final p4 = project(lx - halfSize, farY, zBottom);

    final p5 = project(lx - halfSize, nearY, zTop);
    final p6 = project(lx + halfSize, nearY, zTop);
    final p7 = project(lx + halfSize, farY, zTop);
    final p8 = project(lx - halfSize, farY, zTop);

    if (p1 == null ||
        p2 == null ||
        p3 == null ||
        p4 == null ||
        p5 == null ||
        p6 == null ||
        p7 == null ||
        p8 == null) {
      return;
    }

    final double depthDist = max(nearY, 0.25);
    final double alphaScale = ((14.5 - depthDist) / 14.0).clamp(0.22, 1.0);

    // 1. Zemin temas gölgesi (Contact Shadow)
    final baseFloor = _poly([p1, p2, p3, p4]);
    canvas.drawPath(
      baseFloor,
      Paint()
        ..color = isTargetShelf
            ? const Color(0xFF14B8A6).withValues(alpha: 0.28 * alphaScale)
            : Colors.black.withValues(alpha: (isCameraActive ? 0.14 : 0.22) * alphaScale)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    if (isCameraActive) {
      // Gerçek kamera açıkken yalnızca yarı saydam AR tel çerçeve & hedef vurgusu çiz
      _drawCameraArOverlayShelf(
        canvas,
        lx: lx,
        p1: p1,
        p2: p2,
        p3: p3,
        p4: p4,
        p5: p5,
        p6: p6,
        p7: p7,
        p8: p8,
        alphaScale: alphaScale,
        isTargetShelf: isTargetShelf,
      );
    } else {
      // Simülasyon modunda gerçekçi çok katlı süpermarket gondol reyonu
      _drawRealisticGondola(
        canvas,
        lx: lx,
        nearY: nearY,
        farY: farY,
        halfSize: halfSize,
        zBottom: zBottom,
        zTop: zTop,
        p1: p1,
        p2: p2,
        p3: p3,
        p4: p4,
        p5: p5,
        p6: p6,
        p7: p7,
        p8: p8,
        project: project,
        alphaScale: alphaScale,
        isTargetShelf: isTargetShelf,
        isDarkMode: isDarkMode,
        gridX: gridX,
        gridY: gridY,
      );
    }

    // 2. Reyon Üstü Bilgi Tabelası
    final double clampedMidY = (nearY + farY) * 0.5;
    if (isTargetShelf && clampedMidY > 0.4 && clampedMidY < 12.0) {
      final anchorPt = project(lx, clampedMidY, zTop + 0.34);
      if (anchorPt != null) {
        _drawTargetProductCard(
          canvas,
          anchorPt,
          clampedMidY,
          isTurkish: isTurkish,
          shelfTitle: shelfTitle,
          shelfProduct: shelfProduct,
          remainingDistanceMeters: remainingDistanceMeters,
        );
      }
    } else if (showAisleBadge && clampedMidY > 1.2 && clampedMidY < 9.0) {
      final badgePt = project(lx, clampedMidY, zTop + 0.24);
      if (badgePt != null) {
        final aisleNumber = max(1, ((gridX + 1) / 2).ceil());
        _drawAisleHeaderBadge(
          canvas,
          badgePt,
          clampedMidY,
          alphaScale,
          isTurkish ? 'R$aisleNumber' : 'A$aisleNumber',
          shelfProduct,
        );
      }
    }
  }

  static void _drawCameraArOverlayShelf(
    Canvas canvas, {
    required double lx,
    required Offset p1,
    required Offset p2,
    required Offset p3,
    required Offset p4,
    required Offset p5,
    required Offset p6,
    required Offset p7,
    required Offset p8,
    required double alphaScale,
    required bool isTargetShelf,
  }) {
    final frontFace = _poly([p1, p2, p6, p5]);
    final leftFace = _poly([p1, p4, p8, p5]);
    final rightFace = _poly([p2, p3, p7, p6]);
    final topFace = _poly([p5, p6, p7, p8]);

    final fillPaint = Paint()
      ..color = isTargetShelf
          ? const Color(0xFF0D9488).withValues(alpha: 0.28 * alphaScale)
          : const Color(0xFF0F172A).withValues(alpha: 0.08 * alphaScale)
      ..style = PaintingStyle.fill;

    canvas.drawPath(frontFace, fillPaint);
    if (lx >= 0) canvas.drawPath(leftFace, fillPaint);
    if (lx <= 0) canvas.drawPath(rightFace, fillPaint);

    final edgePaint = Paint()
      ..color = isTargetShelf
          ? const Color(0xFF2DD4BF).withValues(alpha: 0.90 * alphaScale)
          : Colors.white.withValues(alpha: 0.20 * alphaScale)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isTargetShelf ? 1.8 : 0.7;

    canvas.drawPath(frontFace, edgePaint);
    if (lx >= 0) canvas.drawPath(leftFace, edgePaint);
    if (lx <= 0) canvas.drawPath(rightFace, edgePaint);
    canvas.drawPath(topFace, edgePaint);
  }

  static void _drawRealisticGondola(
    Canvas canvas, {
    required double lx,
    required double nearY,
    required double farY,
    required double halfSize,
    required double zBottom,
    required double zTop,
    required Offset p1,
    required Offset p2,
    required Offset p3,
    required Offset p4,
    required Offset p5,
    required Offset p6,
    required Offset p7,
    required Offset p8,
    required Offset? Function(double, double, double) project,
    required double alphaScale,
    required bool isTargetShelf,
    required bool isDarkMode,
    required int gridX,
    required int gridY,
  }) {
    final frontFace = _poly([p1, p2, p6, p5]);
    final leftFace = _poly([p1, p4, p8, p5]);
    final rightFace = _poly([p2, p3, p7, p6]);
    final topFace = _poly([p5, p6, p7, p8]);

    // Gerçekçi katı mimari derinlik sisi: saydamlık yerine renk geçişi (tam opak)
    final Color fogColor =
        isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFEEF2F6);
    final double fogT = ((1.0 - alphaScale) * 0.52).clamp(0.0, 0.55);

    final Color rawBackPanel = isTargetShelf
        ? const Color(0xFF134E4A)
        : (isDarkMode ? const Color(0xFF1E293B) : const Color(0xFF334155));
    final Color rawSidePanel = isTargetShelf
        ? const Color(0xFF0F766E)
        : (isDarkMode ? const Color(0xFF0F172A) : const Color(0xFF475569));
    final Color rawTopCap = isTargetShelf
        ? const Color(0xFF0D9488)
        : (isDarkMode ? const Color(0xFF334155) : const Color(0xFF64748B));

    final Color backPanel = Color.lerp(rawBackPanel, fogColor, fogT)!;
    final Color sidePanel = Color.lerp(rawSidePanel, fogColor, fogT)!;
    final Color topCap = Color.lerp(rawTopCap, fogColor, fogT)!;

    // Önce yan yüz (koridor tarafındaki yüz), sonra ön yüz (her ikisi %100 opak)
    if (lx >= 0) {
      canvas.drawPath(
        leftFace,
        Paint()
          ..color = sidePanel
          ..style = PaintingStyle.fill,
      );
      _drawShelfTiersOnSideFace(
        canvas,
        xPlane: lx - halfSize,
        nearY: nearY,
        farY: farY,
        project: project,
        alphaScale: 1.0 - fogT * 0.4,
        isTargetShelf: isTargetShelf,
        isDarkMode: isDarkMode,
        seed: gridX * 31 + gridY * 17,
      );
    }
    if (lx <= 0) {
      canvas.drawPath(
        rightFace,
        Paint()
          ..color = sidePanel
          ..style = PaintingStyle.fill,
      );
      _drawShelfTiersOnSideFace(
        canvas,
        xPlane: lx + halfSize,
        nearY: nearY,
        farY: farY,
        project: project,
        alphaScale: 1.0 - fogT * 0.4,
        isTargetShelf: isTargetShelf,
        isDarkMode: isDarkMode,
        seed: gridX * 31 + gridY * 17 + 7,
      );
    }

    // Ön yüz (bize bakan gondol başı / raf yüzü - %100 opak)
    canvas.drawPath(
      frontFace,
      Paint()
        ..shader = ui.Gradient.linear(
          p5,
          p1,
          [backPanel, sidePanel],
        ),
    );
    _drawShelfTiersOnFrontFace(
      canvas,
      lx: lx,
      halfSize: halfSize,
      nearY: nearY,
      project: project,
      alphaScale: 1.0 - fogT * 0.4,
      isTargetShelf: isTargetShelf,
      isDarkMode: isDarkMode,
      seed: gridX * 19 + gridY * 43,
    );

    // Üst kapak plakası (%100 opak)
    canvas.drawPath(
      topFace,
      Paint()
        ..color = topCap
        ..style = PaintingStyle.fill,
    );

    // Baza / tekmelik (en alt metal şerit)
    final baseTopL = project(lx - halfSize, nearY, 0.12);
    final baseTopR = project(lx + halfSize, nearY, 0.12);
    if (baseTopL != null && baseTopR != null) {
      canvas.drawPath(
        _poly([p1, p2, baseTopR, baseTopL]),
        Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.9 * alphaScale),
      );
    }

    // Raf çerçeve konturları
    final borderPaint = Paint()
      ..color = isTargetShelf
          ? const Color(0xFF5EEAD4).withValues(alpha: 0.95 * alphaScale)
          : (isDarkMode ? const Color(0xFF475569) : const Color(0xFF1E293B))
              .withValues(alpha: 0.55 * alphaScale)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isTargetShelf ? 1.8 : 0.9;

    canvas.drawPath(frontFace, borderPaint);
    canvas.drawPath(topFace, borderPaint);
    if (lx >= 0) canvas.drawPath(leftFace, borderPaint);
    if (lx <= 0) canvas.drawPath(rightFace, borderPaint);
  }

  /// Ön raf yüzüne 3 kat raf plankı, renkli ürün kutuları ve fiyat etiketi şeridi çizer.
  static void _drawShelfTiersOnFrontFace(
    Canvas canvas, {
    required double lx,
    required double halfSize,
    required double nearY,
    required Offset? Function(double, double, double) project,
    required double alphaScale,
    required bool isTargetShelf,
    required bool isDarkMode,
    required int seed,
  }) {
    const List<double> tierHeights = [0.34, 0.72, 1.08];
    for (int t = 0; t < tierHeights.length; t++) {
      final double z = tierHeights[t];
      final lPt = project(lx - halfSize + 0.04, nearY, z);
      final rPt = project(lx + halfSize - 0.04, nearY, z);
      if (lPt == null || rPt == null) continue;

      // Ürün paketleri (rafın üstünde sıralı kutular)
      for (int slot = 0; slot < 3; slot++) {
        final double x0 = (lx - halfSize + 0.08) + slot * 0.27;
        final double x1 = x0 + 0.21;
        final double itemH = 0.20 + ((seed + t * 3 + slot) % 3) * 0.04;
        final bl = project(x0, nearY, z + 0.01);
        final br = project(x1, nearY, z + 0.01);
        final tr = project(x1, nearY, z + itemH);
        final tl = project(x0, nearY, z + itemH);
        if (bl == null || br == null || tr == null || tl == null) continue;

        final color = _packagePalette[(seed + t * 5 + slot) % _packagePalette.length];
        canvas.drawPath(
          _poly([bl, br, tr, tl]),
          Paint()
            ..color = color.withValues(alpha: 0.85 * alphaScale)
            ..style = PaintingStyle.fill,
        );
        // Ön etiket bandı
        final labelB = project(x0 + 0.03, nearY, z + 0.06);
        final labelR = project(x1 - 0.03, nearY, z + 0.06);
        final labelTR = project(x1 - 0.03, nearY, z + itemH * 0.65);
        final labelTL = project(x0 + 0.03, nearY, z + itemH * 0.65);
        if (labelB != null && labelR != null && labelTR != null && labelTL != null) {
          canvas.drawPath(
            _poly([labelB, labelR, labelTR, labelTL]),
            Paint()..color = Colors.white.withValues(alpha: 0.55 * alphaScale),
          );
        }
      }

      // Metal raf plankı + ince fiyat şeridi
      canvas.drawLine(
        lPt,
        rPt,
        Paint()
          ..color = (isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0))
              .withValues(alpha: 0.90 * alphaScale)
          ..strokeWidth = (2.6 * alphaScale).clamp(1.0, 3.2),
      );

      final priceL = project(lx - halfSize + 0.06, nearY, z - 0.03);
      final priceR = project(lx + halfSize - 0.06, nearY, z - 0.03);
      if (priceL != null && priceR != null) {
        canvas.drawLine(
          priceL,
          priceR,
          Paint()
            ..color = (isTargetShelf ? const Color(0xFF5EEAD4) : const Color(0xFFFACC15))
                .withValues(alpha: 0.72 * alphaScale)
            ..strokeWidth = (1.6 * alphaScale).clamp(0.8, 2.2),
        );
      }
    }
  }

  /// Koridor yan yüzüne (derinliğe göre uzayan) raf katları ve ürün dizilimi çizer.
  static void _drawShelfTiersOnSideFace(
    Canvas canvas, {
    required double xPlane,
    required double nearY,
    required double farY,
    required Offset? Function(double, double, double) project,
    required double alphaScale,
    required bool isTargetShelf,
    required bool isDarkMode,
    required int seed,
  }) {
    const List<double> tierHeights = [0.34, 0.72, 1.08];
    for (int t = 0; t < tierHeights.length; t++) {
      final double z = tierHeights[t];
      final nPt = project(xPlane, nearY, z);
      final fPt = project(xPlane, farY, z);
      if (nPt == null || fPt == null) continue;

      // Raf üstü ürünler (derinlik boyunca 2 blok)
      final double midY = (nearY + farY) * 0.5;
      final segments = [(nearY + 0.05, midY - 0.03), (midY + 0.03, farY - 0.05)];
      for (int s = 0; s < segments.length; s++) {
        final y0 = segments[s].$1;
        final y1 = segments[s].$2;
        if (y1 <= y0) continue;
        final double itemH = 0.21 + ((seed + t + s) % 2) * 0.05;
        final pA = project(xPlane, y0, z + 0.01);
        final pB = project(xPlane, y1, z + 0.01);
        final pC = project(xPlane, y1, z + itemH);
        final pD = project(xPlane, y0, z + itemH);
        if (pA == null || pB == null || pC == null || pD == null) continue;

        final color = _packagePalette[(seed + t * 3 + s * 2) % _packagePalette.length];
        canvas.drawPath(
          _poly([pA, pB, pC, pD]),
          Paint()..color = color.withValues(alpha: 0.78 * alphaScale),
        );
      }

      canvas.drawLine(
        nPt,
        fPt,
        Paint()
          ..color = (isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1))
              .withValues(alpha: 0.85 * alphaScale)
          ..strokeWidth = (2.2 * alphaScale).clamp(0.9, 2.8),
      );
      if (isTargetShelf) {
        final glowN = project(xPlane, nearY, z - 0.025);
        final glowF = project(xPlane, farY, z - 0.025);
        if (glowN != null && glowF != null) {
          canvas.drawLine(
            glowN,
            glowF,
            Paint()
              ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.75 * alphaScale)
              ..strokeWidth = 1.6,
          );
        }
      }
    }
  }

  /// Hedef ürün veya reyon için yüzen cam görünümlü bilgi kartı çizer.
  static void _drawTargetProductCard(
    Canvas canvas,
    Offset anchor,
    double depth, {
    required bool isTurkish,
    String? shelfTitle,
    Product? shelfProduct,
    double? remainingDistanceMeters,
  }) {
    final double scale = (1.0 / (depth * 0.28 + 0.65)).clamp(0.68, 1.15);
    final String mainTitle = shelfProduct != null
        ? (isTurkish ? shelfProduct.turkishName : shelfProduct.name)
        : (shelfTitle != null && shelfTitle.isNotEmpty
            ? shelfTitle
            : (isTurkish ? 'HEDEF REYON' : 'TARGET AISLE'));

    final String? subtitle = shelfProduct != null
        ? '${shelfProduct.effectivePrice.toStringAsFixed(2)} TL'
            '${remainingDistanceMeters != null ? " • ${remainingDistanceMeters.toStringAsFixed(1)}m" : ""}'
        : (remainingDistanceMeters != null
            ? '${remainingDistanceMeters.toStringAsFixed(1)}m'
            : null);

    final titlePainter = TextPainter(
      text: TextSpan(
        text: '📍 $mainTitle',
        style: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 11.5 * scale,
          fontWeight: FontWeight.w700,
        ),
      ),
      maxLines: 1,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 190 * scale);

    TextPainter? subPainter;
    if (subtitle != null) {
      subPainter = TextPainter(
        text: TextSpan(
          text: subtitle,
          style: GoogleFonts.shareTechMono(
            color: const Color(0xFF5EEAD4),
            fontSize: 10.0 * scale,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 190 * scale);
    }

    final double contentW = max(titlePainter.width, subPainter?.width ?? 0);
    final double contentH = titlePainter.height + (subPainter != null ? subPainter.height + 2 : 0);
    final double cardW = contentW + 20 * scale;
    final double cardH = contentH + 12 * scale;
    final Offset center = Offset(anchor.dx, anchor.dy - cardH * 0.6);
    final rect = Rect.fromCenter(center: center, width: cardW, height: cardH);

    // Bağlantı çubuğu (reyondan karta)
    canvas.drawLine(
      Offset(center.dx, rect.bottom),
      Offset(anchor.dx, anchor.dy + 14 * scale),
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.85)
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      Offset(anchor.dx, anchor.dy + 14 * scale),
      3.5 * scale,
      Paint()..color = const Color(0xFF2DD4BF),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(11 * scale)),
      Paint()..color = const Color(0xEA0F172A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(11 * scale)),
      Paint()
        ..color = const Color(0xFF2DD4BF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    titlePainter.paint(
      canvas,
      Offset(center.dx - titlePainter.width / 2, rect.top + 6 * scale),
    );
    if (subPainter != null) {
      subPainter.paint(
        canvas,
        Offset(
          center.dx - subPainter.width / 2,
          rect.top + 6 * scale + titlePainter.height + 2,
        ),
      );
    }
  }

  static void _drawAisleHeaderBadge(
    Canvas canvas,
    Offset pos,
    double depth,
    double alphaScale,
    String aisleCode,
    Product? shelfProduct,
  ) {
    final double scale = (1.0 / (depth * 0.32 + 0.72)).clamp(0.58, 1.0);
    final label = shelfProduct != null ? '$aisleCode • ${shelfProduct.turkishCategory}' : aisleCode;

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: GoogleFonts.outfit(
          color: Colors.white.withValues(alpha: 0.92),
          fontSize: 9.5 * scale,
          fontWeight: FontWeight.w600,
        ),
      ),
      maxLines: 1,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 110 * scale);

    final rect = Rect.fromCenter(
      center: pos,
      width: tp.width + 12 * scale,
      height: tp.height + 6 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
      Paint()..color = const Color(0xB80F172A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(6 * scale)),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22 * alphaScale)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  static Path _poly(List<Offset> pts) {
    final p = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    p.close();
    return p;
  }
}
