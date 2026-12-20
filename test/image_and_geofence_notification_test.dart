import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:scan_and_go/models/store.dart';
import 'package:scan_and_go/services/geofence_service.dart';
import 'package:scan_and_go/widgets/app_cached_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppCachedImage Widget Tests', () {
    testWidgets('renders fallback icon when imageUrl is empty', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppCachedImage(
              imageUrl: '',
              width: 100,
              height: 100,
              fallbackIcon: Icons.fastfood,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.fastfood), findsOneWidget);
    });

    testWidgets('renders fallback icon with custom borderRadius', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppCachedImage(
              imageUrl: '   ',
              width: 80,
              height: 80,
              borderRadius: BorderRadius.circular(16),
              fallbackIcon: Icons.shopping_bag,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.shopping_bag), findsOneWidget);
      expect(find.byType(ClipRRect), findsOneWidget);
    });
  });

  group('GeofenceService Tests', () {
    final storeA = Store(
      id: 'store_1',
      name: 'Kadıköy Şubesi',
      address: 'Kadıköy, İstanbul',
      latitude: 40.9901,
      longitude: 29.0285,
      radiusInMeters: 50.0,
    );

    final storeB = Store(
      id: 'store_2',
      name: 'Beşiktaş Şubesi',
      address: 'Beşiktaş, İstanbul',
      latitude: 41.0428,
      longitude: 29.0077,
      radiusInMeters: 100.0,
    );

    test('findActiveGeofencedStore correctly detects store when user is within radius', () {
      // Exact location of storeA
      final insidePosition = Position(
        latitude: 40.9901,
        longitude: 29.0285,
        timestamp: DateTime.now(),
        accuracy: 5.0,
        altitude: 0.0,
        altitudeAccuracy: 0.0,
        heading: 0.0,
        headingAccuracy: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
      );

      final matched = GeofenceService.findActiveGeofencedStore(insidePosition, [storeA, storeB]);
      expect(matched, isNotNull);
      expect(matched?.id, equals('store_1'));
      expect(matched?.name, equals('Kadıköy Şubesi'));
    });

    test('findActiveGeofencedStore returns null when user is far away', () {
      // Ankara position far away from both stores
      final farPosition = Position(
        latitude: 39.9334,
        longitude: 32.8597,
        timestamp: DateTime.now(),
        accuracy: 10.0,
        altitude: 0.0,
        altitudeAccuracy: 0.0,
        heading: 0.0,
        headingAccuracy: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
      );

      final matched = GeofenceService.findActiveGeofencedStore(farPosition, [storeA, storeB]);
      expect(matched, isNull);
    });

    test('getDistanceToStore calculates accurate meters distance', () {
      final pos = Position(
        latitude: 40.9901,
        longitude: 29.0285,
        timestamp: DateTime.now(),
        accuracy: 5.0,
        altitude: 0.0,
        altitudeAccuracy: 0.0,
        heading: 0.0,
        headingAccuracy: 0.0,
        speed: 0.0,
        speedAccuracy: 0.0,
      );

      final distance = GeofenceService.getDistanceToStore(pos, storeA);
      expect(distance, equals(0.0));
    });
  });
}
