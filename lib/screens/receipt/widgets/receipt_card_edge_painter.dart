import 'package:flutter/material.dart';

class ReceiptCardEdgePainter extends CustomPainter {
  final Color color;
  final Color borderColor;

  ReceiptCardEdgePainter({required this.color, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final path = Path();
    double x = 0;
    double y = size.height;
    double step = 8;

    path.moveTo(0, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height - step);

    // Jagged bottom edge
    bool up = true;
    while (x < size.width) {
      x += step;
      if (up) {
        path.lineTo(x, y);
      } else {
        path.lineTo(x, y - step);
      }
      up = !up;
    }
    
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawPath(path, paint);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
