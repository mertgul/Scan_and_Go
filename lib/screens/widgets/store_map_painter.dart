import 'dart:math';
import 'package:flutter/material.dart';
import 'package:scan_and_go/utils/pathfinder.dart';

class StoreMapPainter extends CustomPainter {
  final List<List<int>> layout;
  final List<Point<int>> path;
  final List<Map<String, dynamic>> stops;
  final Point<int> entry;
  final Point<int> exit;
  final bool isDark;
  final Point<int> activeTarget;

  StoreMapPainter({
    required this.layout,
    required this.path,
    required this.stops,
    required this.entry,
    required this.exit,
    required this.isDark,
    required this.activeTarget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (layout.isEmpty) return;

    final height = layout.length;
    final width = layout[0].length;

    final cellWidth = size.width / width;
    final cellHeight = size.height / height;

    // Draw Grid Floor Map (obstacles & paths)
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final rect = Rect.fromLTWH(x * cellWidth, y * cellHeight, cellWidth, cellHeight);
        final val = layout[y][x];

        Paint paint;
        if (val == Pathfinder.obstacle) {
          // Shelfobstacle
          paint = Paint()
            ..shader = LinearGradient(
              colors: isDark
                  ? [const Color(0xFF334155), const Color(0xFF1E293B)]
                  : [Colors.grey.shade300, Colors.grey.shade200],
            ).createShader(rect);

          // Draw rounded rectangle for obstacles to look premium
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(6)),
            paint,
          );

          // Draw top accent line on shelf
          final accentPaint = Paint()
            ..color = isDark ? Colors.teal.shade800.withValues(alpha: 0.5) : Colors.teal.shade200
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(6)),
            accentPaint,
          );
        } else {
          // Empty path tiles
          paint = Paint()
            ..color = isDark ? Colors.grey.shade900.withValues(alpha: 0.1) : Colors.grey.shade100.withValues(alpha: 0.5)
            ..style = PaintingStyle.fill;
          canvas.drawRect(rect, paint);
        }
      }
    }

    // Draw optimized path (Bezier line curve)
    if (path.length > 1) {
      final pathPaint = Paint()
        ..shader = LinearGradient(
          colors: [Colors.teal.shade400, Colors.green.shade400],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4;

      final drawingPath = Path();
      
      // Calculate screen pixel center of cell
      Offset getCellCenter(Point<int> pt) {
        return Offset((pt.x + 0.5) * cellWidth, (pt.y + 0.5) * cellHeight);
      }

      drawingPath.moveTo(getCellCenter(path[0]).dx, getCellCenter(path[0]).dy);

      for (int i = 1; i < path.length; i++) {
        final end = getCellCenter(path[i]);
        drawingPath.lineTo(end.dx, end.dy);
      }

      canvas.drawPath(
        drawingPath,
        Paint()
          ..color = Colors.teal.withValues(alpha: 0.2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawPath(drawingPath, pathPaint);
    }

    // Helper to draw special pin markers on grid cells
    void drawPin(Point<int> pt, Color color, IconData icon, {bool isActive = false}) {
      final center = Offset((pt.x + 0.5) * cellWidth, (pt.y + 0.5) * cellHeight);
      final radius = min(cellWidth, cellHeight) * 0.4;

      if (isActive) {
        final pulsePaint = Paint()
          ..color = color.withValues(alpha: 0.3)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, radius * 1.5, pulsePaint);
      }

      final pinPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      canvas.drawCircle(center, radius, pinPaint);

      final borderPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, radius, borderPaint);

      final textPainter = TextPainter(textDirection: TextDirection.ltr);
      textPainter.text = TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: radius * 1.1,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: Colors.white,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        center - Offset(textPainter.width / 2, textPainter.height / 2),
      );
    }

    drawPin(entry, Colors.blue, Icons.login, isActive: entry == activeTarget);
    drawPin(exit, Colors.green, Icons.logout, isActive: exit == activeTarget);

    for (int i = 0; i < stops.length; i++) {
      final pt = stops[i]['point'] as Point<int>;
      drawPin(pt, Colors.amber.shade800, Icons.shopping_basket, isActive: pt == activeTarget);
    }
  }

  @override
  bool shouldRepaint(covariant StoreMapPainter oldDelegate) {
    return oldDelegate.layout != layout ||
        oldDelegate.path != path ||
        oldDelegate.stops != stops ||
        oldDelegate.entry != entry ||
        oldDelegate.exit != exit ||
        oldDelegate.isDark != isDark ||
        oldDelegate.activeTarget != activeTarget;
  }
}
