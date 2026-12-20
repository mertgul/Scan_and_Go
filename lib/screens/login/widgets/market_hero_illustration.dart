import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Akıllı market giriş ekranına özel, tekerlekli market arabası, taze ürünler
/// ve QR/barkod okutan müşteri vektör illüstrasyonu + animasyon katmanı.
class MarketHeroIllustration extends StatelessWidget {
  final Animation<double> rollProgress;
  final Animation<double> idleProgress;
  final bool isSignUp;
  final bool isDark;

  const MarketHeroIllustration({
    super.key,
    required this.rollProgress,
    required this.idleProgress,
    required this.isSignUp,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([rollProgress, idleProgress]),
      builder: (context, _) {
        final bob = math.sin(idleProgress.value * math.pi * 2) * 3.0;
        final scanPulse = 0.5 + 0.5 * math.sin(idleProgress.value * math.pi * 2);
        return Transform.translate(
          offset: Offset(0, bob * 0.45),
          child: SizedBox(
            width: 175,
            height: 158,
            child: CustomPaint(
              painter: _MarketShopperPainter(
                wheelTurn: rollProgress.value * math.pi * 4,
                bobOffset: bob,
                scanPulse: scanPulse,
                isSignUp: isSignUp,
                isDark: isDark,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MarketShopperPainter extends CustomPainter {
  final double wheelTurn;
  final double bobOffset;
  final double scanPulse;
  final bool isSignUp;
  final bool isDark;

  _MarketShopperPainter({
    required this.wheelTurn,
    required this.bobOffset,
    required this.scanPulse,
    required this.isSignUp,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Yumuşak arka plan yaprak / aura lekesi
    final blobPaint = Paint()
      ..color = (isDark ? const Color(0xFF86EFAC) : const Color(0xFFD9F99D))
          .withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.56, h * 0.54), width: w * 0.84, height: h * 0.72),
      blobPaint,
    );

    // Zemin gölgesi
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.54, h * 0.90), width: w * 0.74, height: 12),
      shadowPaint,
    );

    // 2. Market Müşterisi (sağ tarafta sepeti süren & elinde telefon tutan figür)
    _drawShopper(canvas, w, h);

    // 3. Tekerlekli Akıllı Market Arabası & Taze Ürünler (ön planda)
    _drawSmartCart(canvas, w, h);

    // 4. Süzülen QR Tarama Parıltıları & Taze Market İkonları
    _drawFloatingSparkles(canvas, w, h);
  }

  void _drawShopper(Canvas canvas, double w, double h) {
    final centerX = w * 0.67;

    // Bacaklar
    final pantsPaint = Paint()..color = const Color(0xFF1E293B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 10, h * 0.58, 9, h * 0.28),
        const Radius.circular(4),
      ),
      pantsPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX + 3, h * 0.58, 9, h * 0.28),
        const Radius.circular(4),
      ),
      pantsPaint,
    );

    // Ayakkabılar
    final shoePaint = Paint()..color = const Color(0xFFF8FAFC);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 13, h * 0.84, 13, 6),
        const Radius.circular(3),
      ),
      shoePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX + 2, h * 0.84, 13, 6),
        const Radius.circular(3),
      ),
      shoePaint,
    );

    // Gövde (taze market önlüğü / ceket)
    final jacketPaint = Paint()
      ..color = isSignUp ? const Color(0xFF15803D) : const Color(0xFF2B591B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 14, h * 0.36, 28, 38),
        const Radius.circular(11),
      ),
      jacketPaint,
    );

    // Market önlüğü yakası / detay çizgisi
    final apronPaint = Paint()..color = const Color(0xFFA3E635);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(centerX - 9, h * 0.42, 18, 25),
        const Radius.circular(7),
      ),
      apronPaint,
    );

    // Kafa & Saç
    final skinPaint = Paint()..color = const Color(0xFFF4C5A3);
    canvas.drawCircle(Offset(centerX, h * 0.26), 12.5, skinPaint);

    final hairPaint = Paint()..color = const Color(0xFF27272A);
    final hairPath = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(centerX, h * 0.245), radius: 13.2),
        math.pi * 0.92,
        math.pi * 1.18,
      );
    canvas.drawPath(hairPath, hairPaint);

    // Gülümseyen yüz / gözler
    final eyePaint = Paint()..color = const Color(0xFF1E293B);
    canvas.drawCircle(Offset(centerX - 4, h * 0.26), 1.4, eyePaint);
    canvas.drawCircle(Offset(centerX + 3.5, h * 0.26), 1.4, eyePaint);

    // Sağ kol: Yukarıda akıllı telefon + QR tarama ışığı tutuyor
    final armPaint = Paint()
      ..color = const Color(0xFF2B591B)
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final phoneHand = Offset(w * 0.85, h * 0.28 + bobOffset * 0.4);
    final armPath = Path()
      ..moveTo(centerX + 11, h * 0.41)
      ..quadraticBezierTo(w * 0.83, h * 0.43, phoneHand.dx, phoneHand.dy);
    canvas.drawPath(armPath, armPaint);

    // Sol kol: Market arabasını tutuyor
    final leftArmPath = Path()
      ..moveTo(centerX - 11, h * 0.42)
      ..quadraticBezierTo(w * 0.50, h * 0.49, w * 0.47, h * 0.53);
    canvas.drawPath(leftArmPath, armPaint);

    // Elindeki telefon + parlayan QR ekran
    canvas.save();
    canvas.translate(phoneHand.dx, phoneHand.dy - 6);
    canvas.rotate(0.14);
    final phoneBody = Paint()..color = const Color(0xFF0F172A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -15, 18, 28), const Radius.circular(4)),
      phoneBody,
    );
    final screenPaint = Paint()..color = const Color(0xFFECFDF5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-6.5, -11.5, 13, 21), const Radius.circular(2.5)),
      screenPaint,
    );
    // QR mini kareler
    final qrPaint = Paint()..color = const Color(0xFF15803D);
    canvas.drawRect(const Rect.fromLTWH(-4, -8, 4, 4), qrPaint);
    canvas.drawRect(const Rect.fromLTWH(1, -8, 3, 4), qrPaint);
    canvas.drawRect(const Rect.fromLTWH(-4, -2, 3, 4), qrPaint);
    canvas.drawRect(const Rect.fromLTWH(0.5, -1.5, 4, 3.5), qrPaint);
    // Hareketli lazer tarama çizgisi
    final laserPaint = Paint()
      ..color = Color.lerp(const Color(0xFF22C55E), const Color(0xFFFACC15), scanPulse)!
      ..strokeWidth = 1.6;
    final laserY = -8.0 + (scanPulse * 10.0);
    canvas.drawLine(Offset(-5.5, laserY), Offset(5.5, laserY), laserPaint);
    canvas.restore();
  }

  void _drawSmartCart(Canvas canvas, double w, double h) {
    // Sepet içindeki ürünler (önce çizilir ki sepet çerçevesi önde dursun)
    // 1. Ekmek / Baget
    final breadPaint = Paint()..color = const Color(0xFFF59E0B);
    canvas.save();
    canvas.translate(w * 0.24, h * 0.44);
    canvas.rotate(-0.32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -14, 14, 28), const Radius.circular(7)),
      breadPaint,
    );
    canvas.restore();

    // 2. Süt Kartonu
    final milkPaint = Paint()..color = const Color(0xFFF8FAFC);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.30, h * 0.39, 15, 24), const Radius.circular(2.5)),
      milkPaint,
    );
    final milkBand = Paint()..color = const Color(0xFF38BDF8);
    canvas.drawRect(Rect.fromLTWH(w * 0.30, h * 0.45, 15, 6), milkBand);

    // 3. Taze Kırmızı Elma & Yeşil Yaprak
    final applePaint = Paint()..color = const Color(0xFFEF4444);
    canvas.drawCircle(Offset(w * 0.42, h * 0.49), 9.5, applePaint);
    final leafPaint = Paint()..color = const Color(0xFF4ADE80);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.44, h * 0.42), width: 9, height: 5),
      leafPaint,
    );

    // 4. Yeşil Taze Sebze Yaprakları
    final greensPaint = Paint()..color = const Color(0xFF22C55E);
    canvas.drawCircle(Offset(w * 0.21, h * 0.50), 8, greensPaint);
    canvas.drawCircle(Offset(w * 0.25, h * 0.48), 7, const Color(0xFF16A34A).asPaint());

    // Sepet Gövdesi (yuvarlak köşeli modern alışveriş arabası)
    final basketPath = Path()
      ..moveTo(w * 0.14, h * 0.51)
      ..lineTo(w * 0.49, h * 0.51)
      ..lineTo(w * 0.45, h * 0.72)
      ..lineTo(w * 0.18, h * 0.72)
      ..close();

    final basketFill = Paint()
      ..color = const Color(0xFFECFCCB).withValues(alpha: 0.90)
      ..style = PaintingStyle.fill;
    canvas.drawPath(basketPath, basketFill);

    final framePaint = Paint()
      ..color = const Color(0xFF1A3A12)
      ..strokeWidth = 3.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(basketPath, framePaint);

    // Sepet içi ızgara çizgileri
    final gridPaint = Paint()
      ..color = const Color(0xFF4D7C0F).withValues(alpha: 0.45)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(w * 0.25, h * 0.52), Offset(w * 0.26, h * 0.71), gridPaint);
    canvas.drawLine(Offset(w * 0.36, h * 0.52), Offset(w * 0.36, h * 0.71), gridPaint);
    canvas.drawLine(Offset(w * 0.16, h * 0.61), Offset(w * 0.47, h * 0.61), gridPaint);

    // Tutma kolu & alt şasi
    canvas.drawLine(Offset(w * 0.49, h * 0.51), Offset(w * 0.54, h * 0.45), framePaint);
    canvas.drawLine(Offset(w * 0.45, h * 0.72), Offset(w * 0.47, h * 0.79), framePaint);
    canvas.drawLine(Offset(w * 0.19, h * 0.79), Offset(w * 0.47, h * 0.79), framePaint);

    // Dönen tekerlekler
    _drawWheel(canvas, Offset(w * 0.22, h * 0.85), 7.2);
    _drawWheel(canvas, Offset(w * 0.44, h * 0.85), 7.2);
  }

  void _drawWheel(Canvas canvas, Offset center, double radius) {
    final outer = Paint()..color = const Color(0xFF0F172A);
    final hub = Paint()..color = const Color(0xFFA3E635);
    canvas.drawCircle(center, radius, outer);
    canvas.drawCircle(center, radius * 0.45, hub);

    final spokePaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 1.3;
    final dx = math.cos(wheelTurn) * radius * 0.6;
    final dy = math.sin(wheelTurn) * radius * 0.6;
    canvas.drawLine(center - Offset(dx, dy), center + Offset(dx, dy), spokePaint);
  }

  void _drawFloatingSparkles(Canvas canvas, double w, double h) {
    final sparklePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45 + scanPulse * 0.45);
    _drawFourPointStar(canvas, Offset(w * 0.88, h * 0.14 - bobOffset * 0.5), 5.0, sparklePaint);
    _drawFourPointStar(canvas, Offset(w * 0.12, h * 0.36 + bobOffset * 0.5), 4.0, sparklePaint);
    _drawFourPointStar(canvas, Offset(w * 0.48, h * 0.23 - bobOffset * 0.3), 3.6, sparklePaint);
  }

  void _drawFourPointStar(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MarketShopperPainter oldDelegate) {
    return oldDelegate.wheelTurn != wheelTurn ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.scanPulse != scanPulse ||
        oldDelegate.isSignUp != isSignUp ||
        oldDelegate.isDark != isDark;
  }
}

extension on Color {
  Paint asPaint() => Paint()..color = this;
}
