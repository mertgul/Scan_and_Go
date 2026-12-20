import 'package:flutter/material.dart';

class QrScannerOverlayShape extends ShapeBorder {
  final Color borderColor;
  final double borderWidth;
  final double borderLength;
  final double borderRadius;
  final double cutOutSize;

  const QrScannerOverlayShape({
    this.borderColor = Colors.red,
    this.borderWidth = 3.0,
    this.borderLength = 40.0,
    this.borderRadius = 0.0,
    this.cutOutSize = 250.0,
  });

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(10);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..addOval(Rect.fromCircle(
          center: rect.center,
          radius:
              rect.width < rect.height ? rect.width / 2.0 : rect.height / 2.0));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRect(rect);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final width = rect.width;
    final height = rect.height;
    final boxWidth = cutOutSize;
    final boxHeight = cutOutSize;

    final left = (width - boxWidth) / 2;
    final top = (height - boxHeight) / 2 - 40; // shift slightly up
    final right = left + boxWidth;
    final bottom = top + boxHeight;

    final backgroundPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    // Outer mask
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(rect),
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(left, top, right, bottom),
              Radius.circular(borderRadius),
            ),
          ),
      ),
      backgroundPaint,
    );

    // Border corners
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final path = Path();
    // Top-Left
    path.moveTo(left, top + borderLength);
    path.lineTo(left, top + borderRadius);
    path.arcToPoint(Offset(left + borderRadius, top),
        radius: Radius.circular(borderRadius));
    path.lineTo(left + borderLength, top);

    // Top-Right
    path.moveTo(right - borderLength, top);
    path.lineTo(right - borderRadius, top);
    path.arcToPoint(Offset(right, top + borderRadius),
        radius: Radius.circular(borderRadius));
    path.lineTo(right, top + borderLength);

    // Bottom-Left
    path.moveTo(left, bottom - borderLength);
    path.lineTo(left, bottom - borderRadius);
    path.arcToPoint(Offset(left + borderRadius, bottom),
        radius: Radius.circular(borderRadius),
        rotation: 90,
        clockwise: false);
    path.lineTo(left + borderLength, bottom);

    // Bottom-Right
    path.moveTo(right - borderLength, bottom);
    path.lineTo(right - borderRadius, bottom);
    path.arcToPoint(Offset(right, bottom - borderRadius),
        radius: Radius.circular(borderRadius));
    path.lineTo(right, bottom - borderLength);

    canvas.drawPath(path, borderPaint);
  }

  @override
  ShapeBorder scale(double t) {
    return QrScannerOverlayShape(
      borderColor: borderColor,
      borderWidth: borderWidth * t,
      borderLength: borderLength * t,
      borderRadius: borderRadius * t,
      cutOutSize: cutOutSize * t,
    );
  }
}
