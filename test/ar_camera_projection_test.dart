import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/screens/ar/widgets/ar_camera_projection.dart';

void main() {
  group('ArCameraProjection', () {
    ArCameraProjection build({double heading = 90}) {
      return ArCameraProjection(
        width: 400,
        height: 800,
        userPos: const Point<int>(0, 0),
        headingDegrees: heading,
      );
    }

    test('uzaktaki zemin noktaları ufuk çizgisine yaklaşır', () {
      final projection = build();

      final near = projection.project(0, 1, 0)!;
      final far = projection.project(0, 6, 0)!;

      // Önceki projeksiyonda uzak noktalar daha aşağı düşüyordu.
      expect(far.dy, lessThan(near.dy));
      expect(near.dy, greaterThan(projection.horizonY));
      expect(far.dy, greaterThan(projection.horizonY));
    });

    test('yatay eksen aynalanmaz', () {
      // Güneye bakan kullanıcı için doğudaki nesne sol tarafta olmalı.
      final projection = build(heading: 90);
      final local = projection.toCamera(1, 0);

      expect(local.y, closeTo(0, 1e-9));
      expect(local.x, closeTo(-1, 1e-9));

      final projected = projection.project(local.x, 2, 0)!;
      expect(projected.dx, lessThan(projection.centerX));
    });

    test('reyon üst yüzü zeminden daha yukarıda görünür', () {
      final projection = build();

      final floor = projection.project(0, 3, 0)!;
      final top = projection.project(0, 3, 0.72)!;

      expect(top.dy, lessThan(floor.dy));
    });

    test('kameranın arkasındaki noktalar projekte edilmez', () {
      final projection = build();

      expect(projection.project(0, 0, 0), isNull);
      expect(projection.project(0, -1, 0), isNull);
    });
  });
}
