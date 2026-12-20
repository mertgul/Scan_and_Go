import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/core/utils/app_haptics.dart';
import 'package:scan_and_go/widgets/common/app_shimmer.dart';
import 'package:scan_and_go/widgets/common/skeletons/product_card_skeleton.dart';
import 'package:scan_and_go/widgets/common/skeletons/receipt_tile_skeleton.dart';
import 'package:scan_and_go/widgets/common/skeletons/store_card_skeleton.dart';
import 'package:scan_and_go/widgets/animations/flying_cart_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Skeleton Shimmer Components Tests', () {
    testWidgets('AppShimmer renders child correctly in light mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: AppShimmer(
              child: Container(width: 100, height: 100, color: Colors.blue),
            ),
          ),
        ),
      );

      expect(find.byType(AppShimmer), findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('AppShimmer.box helper creates styled box', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => AppShimmer.box(
                context: context,
                width: 80,
                height: 20,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AppShimmer), findsOneWidget);
    });

    testWidgets('ProductCardSkeleton horizontal variant renders without layout errors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ProductCardSkeleton.horizontal(),
                  ProductCardSkeleton.horizontal(),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byType(ProductCardSkeleton), findsNWidgets(2));
      expect(find.byType(AppShimmer), findsNWidgets(2));
    });

    testWidgets('ProductCardSkeleton grid variant renders without layout errors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: ProductCardSkeleton.grid(),
            ),
          ),
        ),
      );

      expect(find.byType(ProductCardSkeleton), findsOneWidget);
    });

    testWidgets('ReceiptTileSkeleton renders list tile structure', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ReceiptTileSkeleton(),
          ),
        ),
      );

      expect(find.byType(ReceiptTileSkeleton), findsOneWidget);
      expect(find.byType(AppShimmer), findsOneWidget);
    });

    testWidgets('StoreCardSkeleton renders store card structure', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StoreCardSkeleton(),
          ),
        ),
      );

      expect(find.byType(StoreCardSkeleton), findsOneWidget);
      expect(find.byType(AppShimmer), findsOneWidget);
    });
  });

  group('Haptic Feedback Utility Tests', () {
    test('AppHaptics methods execute safely across environments', () async {
      // Should not throw any unhandled exceptions
      await AppHaptics.scanSuccess();
      await AppHaptics.buttonTap();
      await AppHaptics.warning();
      await AppHaptics.selection();
      expect(true, isTrue);
    });
  });

  group('Flying Cart Micro-Interaction Tests', () {
    testWidgets('FlyingCartOverlay executes animation and completes callback', (tester) async {
      bool completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    FlyingCartOverlay.show(
                      context,
                      startOffset: const Offset(100, 100),
                      targetOffset: const Offset(200, 400),
                      onComplete: () {
                        completed = true;
                      },
                    );
                  },
                  child: const Text('Fly'),
                );
              },
            ),
          ),
        ),
      );

      // Tap to trigger animation
      await tester.tap(find.text('Fly'));
      await tester.pump();

      // Verify overlay has appeared
      expect(find.byType(Positioned), findsWidgets);

      // Advance animation through completion
      await tester.pump(const Duration(milliseconds: 600));

      expect(completed, isTrue);
    });
  });
}
