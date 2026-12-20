// AR canvas simülasyonunun tek karelik önizlemelerini üretir.
//
// Kullanım:
//   flutter test tool/ar_scene_preview.dart
//
// Çıktılar:
//   build/ar_preview_corridor.png  -> düz koridor, iki yanda reyonlar, hedef portal
//   build/ar_preview_objects.png   -> sandık + engel görünümü
//
// Bu dosya `flutter test` komutunun varsayılan `test/` taramasına dahil
// değildir; yalnızca görsel kontrol için elle çalıştırılır.
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/screens/ar/widgets/ar_perspective_painter.dart';
import 'package:scan_and_go/utils/pathfinder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<File> render(
    WidgetTester tester,
    String name,
    ArPerspectivePainter painter,
  ) async {
    const Size size = Size(390, 844);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // google_fonts, test ortamında ağ erişimi olmadığı için font indirmeyi
    // başaramaz. Bu hata görselin üretilmesini engellemez; yalnızca test
    // çerçevesine "yakalanmamış hata" olarak düşmesini engelliyoruz.
    runZonedGuarded(
      () => painter.paint(canvas, size),
      (error, stack) {},
    );

    final picture = recorder.endRecording();

    // `toImage` gerçek asenkron iş yapar; testin sahte zamanlayıcısında
    // tamamlanmadığı için `runAsync` içinde çalıştırılır.
    final file = await tester.runAsync(() async {
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      expect(bytes, isNotNull);

      final output = File('build/ar_preview_$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
      return output;
    });

    // ignore: avoid_print
    print('AR önizleme yazıldı: ${file!.absolute.path}');
    return file;
  }

  testWidgets('AR sahne önizlemelerini PNG olarak yazar', (tester) async {
    // Kullanıcı (2,5) noktasında kuzeye (heading 270) bakıyor. Koridor
    // boyunca iki yanda reyonlar var; hedef portal düz ileride.
    await render(
      tester,
      'corridor',
      ArPerspectivePainter(
        isCalibrated: true,
        path: const [
          Point<int>(2, 5),
          Point<int>(2, 4),
          Point<int>(2, 3),
          Point<int>(2, 2),
        ],
        activeIndex: 0,
        userPos: const Point<int>(2, 5),
        userHeading: 270,
        pulseValue: 0.35,
        layout: Pathfinder.getDefaultLayout(),
        isMoving: true,
        isTurkish: true,
        hasChest: false,
        hasObstacle: false,
      ),
    );

    // Sandık ve engel çizimlerini ayrı karede kontrol et.
    await render(
      tester,
      'objects',
      ArPerspectivePainter(
        isCalibrated: true,
        path: const [
          Point<int>(2, 5),
          Point<int>(2, 4),
          Point<int>(2, 3),
          Point<int>(2, 2),
        ],
        activeIndex: 1,
        userPos: const Point<int>(2, 4),
        userHeading: 270,
        pulseValue: 0.6,
        layout: Pathfinder.getDefaultLayout(),
        isMoving: false,
        isTurkish: true,
        hasChest: true,
        chestPos: const Point<int>(3, 3),
        hasObstacle: true,
        obstaclePos: const Point<int>(2, 3),
      ),
    );
  });
}
