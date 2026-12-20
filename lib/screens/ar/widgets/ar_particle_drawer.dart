import 'dart:math';
import 'package:flutter/material.dart';

class ArParticleDrawer {
  static void draw(
    Canvas canvas,
    double pulseValue,
    Offset? Function(double, double, double) project,
  ) {
    final particlePaint = Paint()
      ..color = Colors.teal.shade300.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 20; i++) {
      final double rx = sin(i * 1.8) * 4.5;
      // Parçacıklar zeminin üstünde süzülsün; negatif z değerleri zemini
      // delip geçiyormuş gibi görünüyordu.
      final double ry = 0.5 + ((cos(i * 2.5) * 5.0 + 5.0) - (pulseValue * 5.0)) % 9.0;
      final double rz = 0.15 + (sin(i * 3.5) * 0.5 + 0.5) * 1.25;

      final p = project(rx, ry, rz);
      if (p != null) {
        final double size = max(0.5, (10.0 - ry) * 0.35);
        canvas.drawCircle(p, size, particlePaint);

        if (ry < 3.5) {
          final haloPaint = Paint()
            ..color = Colors.teal.shade300.withValues(alpha: 0.06)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(p, size * 2.5, haloPaint);
        }
      }
    }
  }
}
