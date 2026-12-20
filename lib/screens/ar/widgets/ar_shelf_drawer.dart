import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ArShelfDrawer {
  static void draw(
    Canvas canvas,
    double lx,
    double ly,
    Offset? Function(double, double, double) project,
    bool isTurkish, {
    bool isTargetShelf = false,
    String? shelfTitle,
  }) {
    const double halfSize = 0.5;
    // z artık zeminden yukarı yükseklik: 0 = zemin, 0.72 = reyon üstü.
    const double zBottom = 0.0;
    const double zTop = 0.72;

    final p1 = project(lx - halfSize, ly - halfSize, zBottom);
    final p2 = project(lx + halfSize, ly - halfSize, zBottom);
    final p3 = project(lx + halfSize, ly + halfSize, zBottom);
    final p4 = project(lx - halfSize, ly + halfSize, zBottom);

    final p5 = project(lx - halfSize, ly - halfSize, zTop);
    final p6 = project(lx + halfSize, ly - halfSize, zTop);
    final p7 = project(lx + halfSize, ly + halfSize, zTop);
    final p8 = project(lx - halfSize, ly + halfSize, zTop);

    if (p1 == null || p2 == null || p3 == null || p4 == null ||
        p5 == null || p6 == null || p7 == null || p8 == null) {
      return;
    }

    final double alphaScale = ((14.0 - ly) / 14.0).clamp(0.18, 0.9);

    // 1. Zemin Gölgesi (Pod Base Glow)
    final baseFloor = Path()..moveTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..lineTo(p3.dx, p3.dy)..lineTo(p4.dx, p4.dy)..close();
    canvas.drawPath(
      baseFloor,
      Paint()
        ..color = isTargetShelf
            ? Colors.tealAccent.withValues(alpha: 0.25 * alphaScale)
            : const Color(0xFF1E293B).withValues(alpha: 0.2 * alphaScale)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // 2. Ön ve Yan Yüzeyler (Grounded Sleek Solid Shading)
    final faceColor = isTargetShelf
        ? const Color(0xFF0F766E).withValues(alpha: 0.45 * alphaScale)
        : const Color(0xFF1E293B).withValues(alpha: 0.22 * alphaScale);

    final frontFace = Path()..moveTo(p1.dx, p1.dy)..lineTo(p2.dx, p2.dy)..lineTo(p6.dx, p6.dy)..lineTo(p5.dx, p5.dy)..close();
    final leftFace = Path()..moveTo(p1.dx, p1.dy)..lineTo(p4.dx, p4.dy)..lineTo(p8.dx, p8.dy)..lineTo(p5.dx, p5.dy)..close();
    final rightFace = Path()..moveTo(p2.dx, p2.dy)..lineTo(p3.dx, p3.dy)..lineTo(p7.dx, p7.dy)..lineTo(p6.dx, p6.dy)..close();
    final topFace = Path()..moveTo(p5.dx, p5.dy)..lineTo(p6.dx, p6.dy)..lineTo(p7.dx, p7.dy)..lineTo(p8.dx, p8.dy)..close();

    final fillPaint = Paint()
      ..color = faceColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(frontFace, fillPaint);
    if (lx >= 0) canvas.drawPath(leftFace, fillPaint);
    if (lx <= 0) canvas.drawPath(rightFace, fillPaint);

    // Üst Reyon Kapağı (Top Plate)
    final topPaint = Paint()
      ..color = isTargetShelf
          ? const Color(0xFF14B8A6).withValues(alpha: 0.65 * alphaScale)
          : const Color(0xFF334155).withValues(alpha: 0.35 * alphaScale)
      ..style = PaintingStyle.fill;
    canvas.drawPath(topFace, topPaint);

    // Kenar Çizgileri (Subtle Clean Outline)
    final borderPaint = Paint()
      ..color = isTargetShelf
          ? Colors.tealAccent.withValues(alpha: 0.8 * alphaScale)
          : Colors.blueGrey.withValues(alpha: 0.3 * alphaScale)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isTargetShelf ? 1.5 : 0.8;

    canvas.drawPath(frontFace, borderPaint);
    canvas.drawPath(topFace, borderPaint);

    // 3. Havada Süzülen Şık AR Tabela (Floating Billboard Banner)
    // Yalnızca hedef reyonda etiket gösterilir; her reyon hücresine etiket
    // basılınca sahne okunamaz hale geliyordu.
    if (isTargetShelf && ly > 0.8 && ly < 10.0) {
      final billboardPoint = project(lx, ly, zTop + 0.5);
      if (billboardPoint != null) {
        final title = shelfTitle ?? (isTurkish ? "REYON" : "AISLE");
        final double textScale = (1.0 / (ly * 0.4 + 0.6)).clamp(0.65, 1.2);

        final textPainter = TextPainter(
          text: TextSpan(
            text: isTargetShelf ? '📍 $title' : title,
            style: GoogleFonts.outfit(
              color: isTargetShelf ? Colors.white : Colors.tealAccent.shade100,
              fontSize: 10.0 * textScale,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final bgWidth = textPainter.width + 12 * textScale;
        final bgHeight = textPainter.height + 6 * textScale;
        final bgRect = Rect.fromCenter(center: billboardPoint, width: bgWidth, height: bgHeight);

        // Tabela Arka Planı
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, Radius.circular(6 * textScale)),
          Paint()
            ..color = isTargetShelf
                ? const Color(0xFF0F766E).withValues(alpha: 0.9)
                : const Color(0xFF0F172A).withValues(alpha: 0.65 * alphaScale)
            ..style = PaintingStyle.fill,
        );

        // Tabela Kenarlığı
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, Radius.circular(6 * textScale)),
          Paint()
            ..color = isTargetShelf
                ? Colors.tealAccent
                : Colors.teal.withValues(alpha: 0.4 * alphaScale)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );

        textPainter.paint(
          canvas,
          Offset(billboardPoint.dx - textPainter.width / 2, billboardPoint.dy - textPainter.height / 2),
        );
      }
    }
  }
}
