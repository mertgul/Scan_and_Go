import 'dart:math';
import 'dart:ui';

/// AR sahnesinde kullanılan perspektif (pinhole) kamera projeksiyonu.
///
/// Dünya koordinatları:
/// - `x`: sağa (doğu) doğru grid ekseni,
/// - `y`: ileri (güney) doğru grid ekseni,
/// - `z`: zeminden yukarı doğru yükseklik (grid birimi, 1 hücre ≈ 1.6m).
///
/// Sürekli alt-hücre koordinatları (`cameraX`, `cameraY`) desteklenir; böylece
/// yürüyüş ve dönüşler kesik atlamalar yerine 60 FPS akıcılıkta çalışır.
class ArCameraProjection {
  /// Kameranın zeminden yüksekliği (grid birimi).
  static const double defaultEyeHeight = 0.92;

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
  final double? cameraX;
  final double? cameraY;

  ArCameraProjection({
    required this.width,
    required this.height,
    required this.userPos,
    required double headingDegrees,
    double? horizonY,
    double? focalLength,
    this.eyeHeight = defaultEyeHeight,
    this.cameraX,
    this.cameraY,
  })  : horizonY = horizonY ?? height * 0.43,
        centerX = width / 2,
        focalLength = focalLength ?? max(width, 320) * 0.92,
        headingRad = headingDegrees * pi / 180.0;

  double get originX => cameraX ?? (userPos?.x.toDouble() ?? 0.0);
  double get originY => cameraY ?? (userPos?.y.toDouble() ?? 0.0);
  bool get hasOrigin => (cameraX != null && cameraY != null) || userPos != null;

  /// Grid koordinat farkını kamera uzayına çevirir.
  ///
  /// Dönen `x` sağ tarafı (+), `y` ileri yönü (+) temsil eder.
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

  /// Grid noktasını doğrudan projekte eder (tam sayı veya alt-hücre).
  Offset? projectGrid(int gx, int gy, double z) {
    if (!hasOrigin) return null;
    final local = toCamera(gx.toDouble() - originX, gy.toDouble() - originY);
    return project(local.x, local.y, z);
  }

  /// Dünya uzayındaki sürekli (double) koordinatı doğrudan projekte eder.
  Offset? projectWorld(double wx, double wy, double z) {
    if (!hasOrigin) return null;
    final local = toCamera(wx - originX, wy - originY);
    return project(local.x, local.y, z);
  }

  /// İki 3B kamera noktası arasındaki doğruyu yakın kırpma düzlemine (`nearClip`)
  /// göre kırparak her iki ucunu projekte eder. Yakından geçerken objelerin aniden
  /// kaybolmasını önler.
  ({Offset a, Offset b})? projectClippedSegment(
    ({double x, double y, double z}) p1,
    ({double x, double y, double z}) p2,
  ) {
    var a = p1;
    var b = p2;
    const double clipY = nearClip + 0.02;

    if (a.y <= clipY && b.y <= clipY) return null;
    if (a.y < clipY) {
      final t = (clipY - a.y) / (b.y - a.y);
      a = (
        x: a.x + (b.x - a.x) * t,
        y: clipY,
        z: a.z + (b.z - a.z) * t,
      );
    } else if (b.y < clipY) {
      final t = (clipY - b.y) / (a.y - b.y);
      b = (
        x: b.x + (a.x - b.x) * t,
        y: clipY,
        z: b.z + (a.z - b.z) * t,
      );
    }

    final sa = project(a.x, a.y, a.z);
    final sb = project(b.x, b.y, b.z);
    if (sa == null || sb == null) return null;
    return (a: sa, b: sb);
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
