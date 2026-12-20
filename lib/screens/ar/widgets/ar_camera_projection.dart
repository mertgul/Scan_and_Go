import 'dart:math';
import 'dart:ui';

/// AR sahnesinde kullanılan basit iğne deliği (pinhole) kamera projeksiyonu.
///
/// Dünya koordinatları:
/// - `x`: sağa (doğu) doğru grid ekseni,
/// - `y`: ileri (güney) doğru grid ekseni,
/// - `z`: zeminden yukarı doğru yükseklik (grid birimi).
///
/// Kamera kullanıcının konumunda durur ve `headingDegrees` yönüne bakar.
/// Böylece ilerideki noktalar ufuk çizgisine yaklaşır, yakındaki noktalar
/// ekranın altına doğru büyür. Bu, önceki ters projeksiyonun aksine doğru
/// perspektif hissini verir.
class ArCameraProjection {
  /// Kameranın zeminden yüksekliği (grid birimi). 1 hücre ~2 m kabul edilir.
  static const double defaultEyeHeight = 0.85;

  /// Kameranın hemen önündeki noktaların sonsuza kaçmasını engelleyen eşik.
  static const double nearClip = 0.08;

  final double width;
  final double height;
  final double horizonY;
  final double centerX;
  final double focalLength;
  final double eyeHeight;
  final double headingRad;
  final Point<int>? userPos;

  ArCameraProjection({
    required this.width,
    required this.height,
    required this.userPos,
    required double headingDegrees,
    double? horizonY,
    double? focalLength,
    this.eyeHeight = defaultEyeHeight,
  })  : horizonY = horizonY ?? height * 0.42,
        centerX = width / 2,
        focalLength = focalLength ?? width * 0.9,
        headingRad = headingDegrees * pi / 180.0;

  /// Grid koordinat farkını kamera uzayına çevirir.
  ///
  /// Dönen `x` sağ tarafı (+), `y` ileri yönü (+) temsil eder. Yatay eksen
  /// önceki sürümde aynalandığı için reyonlar ters tarafta görünüyordu.
  ({double x, double y}) toCamera(double dx, double dy) {
    final double c = cos(headingRad);
    final double s = sin(headingRad);
    return (x: -dx * s + dy * c, y: dx * c + dy * s);
  }

  /// Kamera uzayındaki 3B noktayı ekran koordinatına projekte eder.
  Offset? project(double lx, double ly, double lz) {
    if (ly <= nearClip) return null;
    final double sx = centerX + focalLength * lx / ly;
    final double sy = horizonY + focalLength * (eyeHeight - lz) / ly;
    return Offset(sx, sy);
  }

  /// Grid noktasını doğrudan projekte eder.
  Offset? projectGrid(int gx, int gy, double z) {
    final Point<int>? origin = userPos;
    if (origin == null) return null;
    final ({double x, double y}) local =
        toCamera((gx - origin.x).toDouble(), (gy - origin.y).toDouble());
    return project(local.x, local.y, z);
  }

  /// Verilen derinlikte [cells] hücre genişliğinin ekrandaki karşılığı.
  double widthAtDepth(double depth, [double cells = 1.0]) {
    if (depth <= nearClip) return width;
    return focalLength * cells / depth;
  }

  /// Verilen derinlikte okunabilir bir metin ölçeği üretir.
  double textScaleAtDepth(double depth) {
    return (widthAtDepth(depth, 0.28) / 100.0).clamp(0.55, 1.3);
  }
}
