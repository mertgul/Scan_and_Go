import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/ar_navigation_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/providers/voice_assistant_provider.dart';
import 'package:scan_and_go/screens/ar/ar_navigation_screen.dart';
import 'package:scan_and_go/screens/ar/widgets/ar_camera_projection.dart';
import 'package:scan_and_go/services/ar_navigation_service.dart';
import 'package:scan_and_go/utils/pathfinder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUp(() async {
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ArCameraProjection continuous camera & clipping', () {
    test('supports sub-cell cameraX/cameraY origin smoothly', () {
      final projA = ArCameraProjection(
        width: 400,
        height: 800,
        userPos: const Point<int>(2, 5),
        cameraX: 2.0,
        cameraY: 5.0,
        headingDegrees: 270, // Facing North (-Y)
      );
      final projB = ArCameraProjection(
        width: 400,
        height: 800,
        userPos: const Point<int>(2, 5),
        cameraX: 2.0,
        cameraY: 4.5, // Moved half a cell closer to y=2
        headingDegrees: 270,
      );

      final pA = projA.projectWorld(2.0, 2.0, 0.0)!;
      final pB = projB.projectWorld(2.0, 2.0, 0.0)!;

      // Closer point projects lower on the floor (larger dy)
      expect(pB.dy, greaterThan(pA.dy));
    });

    test('clips segments crossing the near clip plane instead of dropping them', () {
      final proj = ArCameraProjection(
        width: 400,
        height: 800,
        userPos: const Point<int>(0, 0),
        cameraX: 0.0,
        cameraY: 0.0,
        headingDegrees: 90, // Facing +Y
      );

      final clipped = proj.projectClippedSegment(
        (x: 0.0, y: -0.5, z: 0.0), // Behind camera
        (x: 0.0, y: 2.5, z: 0.0), // Ahead of camera
      );

      expect(clipped, isNotNull);
      expect(clipped!.a.dy, greaterThan(clipped.b.dy));
    });
  });

  group('ArNavigationProvider realistic routing & guidance', () {
    test('calibrateAtRouteStart sets position, heading and relative turn cues', () {
      final provider = ArNavigationProvider(arService: MockArNavigationService());
      final product = Product(
        id: 'milk_1',
        name: 'Organic Milk 1L',
        turkishName: 'Organik Süt 1L',
        barcode: '869000000001',
        price: 42.50,
        costPrice: 30.0,
        imageUrl: '',
        category: 'Süt',
        turkishCategory: 'Süt & Kahvaltı',
        description: 'Fresh organic milk',
        turkishDescription: 'Taze organik süt',
        aisleX: 2,
        aisleY: 2,
      );

      // Route goes East (+X) from (0,0) -> (1,0) -> (2,0) then South (+Y) to (2,1)
      provider.setPath(
        const [
          Point<int>(0, 0),
          Point<int>(1, 0),
          Point<int>(2, 0),
          Point<int>(2, 1),
        ],
        'Süt Reyonu',
        true,
        layout: Pathfinder.getDefaultLayout(),
        targetProduct: product,
      );

      expect(provider.calibrateAtRouteStart(true), isTrue);
      expect(provider.isCalibrated, isTrue);
      expect(provider.userPosition, equals(const Point<int>(0, 0)));
      expect(provider.userHeading, closeTo(0.0, 0.1));
      expect(provider.targetProduct?.id, equals('milk_1'));
      expect(provider.remainingDistance, closeTo(6.0, 0.01));

      // Moving along heading 0 -> 0° gives straight ahead cue
      expect(provider.navigationMessage.toLowerCase(), contains('düz'));
    });
  });

  group('ArNavigationScreen layout resilience', () {
    testWidgets('renders calibrated AR HUD and 3D corridor without overflow on narrow 320px screen',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final arProvider = ArNavigationProvider(
        arService: NativeArNavigationService(hardwareSupportedOverride: false),
      );
      arProvider.setPath(
        const [
          Point<int>(2, 5),
          Point<int>(2, 4),
          Point<int>(2, 3),
          Point<int>(2, 2),
        ],
        'Organik Süt',
        true,
        layout: Pathfinder.getDefaultLayout(),
      );
      arProvider.calibrateAtRouteStart(true);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocalizationProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => VoiceAssistantProvider()),
            ChangeNotifierProvider.value(value: arProvider),
          ],
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.5),
            ),
            child: MaterialApp(home: ArNavigationScreen()),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(ArNavigationScreen), findsOneWidget);
    });
  });
}
