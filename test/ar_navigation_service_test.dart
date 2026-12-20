import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:scan_and_go/models/ar_node_3d.dart';
import 'package:scan_and_go/services/ar_navigation_service.dart';
import 'package:scan_and_go/providers/ar_navigation_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpatialAnchor & 3D Math Tests', () {
    test('gridToWorldPosition calculates exact meter coordinates relative to anchor', () {
      final anchor = SpatialAnchor(
        branchId: "sube_kadikoy",
        gridLocation: const Point<int>(2, 4),
        bearing: 0.0, // North facing
        transformMatrix: Matrix4.identity(),
      );

      // Grid (2, 5) -> 1 grid step forward (Z axis)
      final worldPos = anchor.gridToWorldPosition(
        const Point<int>(2, 5),
        floorAltitude: -1.30,
        heightOffset: 0.05,
        cellSizeMeters: 1.0,
      );

      expect(worldPos.x, closeTo(0.0, 0.001));
      expect(worldPos.y, closeTo(-1.25, 0.001)); // -1.30 + 0.05
      expect(worldPos.z, closeTo(1.0, 0.001));
    });

    test('SpatialAnchor bearing rotation rotates world coordinates accurately', () {
      final anchor = SpatialAnchor(
        branchId: "sube_besiktas",
        gridLocation: const Point<int>(0, 0),
        bearing: 90.0, // East facing (90 degrees)
        transformMatrix: Matrix4.identity(),
      );

      // Grid (1, 0) rotated by 90 degrees: dx=1, dz=0 -> worldX = 0, worldZ = 1
      final worldPos = anchor.gridToWorldPosition(
        const Point<int>(1, 0),
        floorAltitude: 0.0,
        cellSizeMeters: 1.0,
      );

      expect(worldPos.x, closeTo(0.0, 0.001));
      expect(worldPos.z, closeTo(1.0, 0.001));
    });
  });

  group('NativeArNavigationService Tests', () {
    late NativeArNavigationService nativeService;

    setUp(() {
      nativeService = NativeArNavigationService(hardwareSupportedOverride: true);
    });

    test('Initializes session when hardware is supported', () async {
      final initialized = await nativeService.initializeAR();
      expect(initialized, isTrue);
      expect(nativeService.isSessionActive, isTrue);
    });

    test('Parses and calibrates scan_go_anchor QR string into SpatialAnchor', () async {
      const qrData = "scan_go_anchor_kadikoy_3_7_180";
      final result = await nativeService.scanAnchor(qrData);

      expect(result, isNotNull);
      expect(result!['branchId'], equals('kadikoy'));
      expect(result['location'], equals(const Point<int>(3, 7)));
      expect(result['bearing'], equals(180.0));

      final anchor = nativeService.currentAnchor;
      expect(anchor, isNotNull);
      expect(anchor!.branchId, equals('kadikoy'));
    });

    test('Generates 3D Floor Arrows with directional yaw towards next step', () async {
      await nativeService.scanAnchor("scan_go_anchor_sube1_0_0_0");
      nativeService.onPlaneDetected(-1.20);

      final path = [
        const Point<int>(0, 0),
        const Point<int>(0, 1),
        const Point<int>(0, 2),
      ];

      final nodes = nativeService.generatePathNodes(path, cellSizeMeters: 0.8);
      expect(nodes.length, equals(3));
      expect(nodes.first.type, equals(ArNodeType.floorArrow));
      expect(nodes.first.position.y, closeTo(-1.17, 0.01)); // -1.20 + 0.03 height offset
    });

    test('Generates floating shelf billboard node at 2.1m height', () {
      final billboard = nativeService.createShelfBillboardNode(
        const Point<int>(5, 8),
        "Organik Süt Reyonu",
        heightOffset: 2.1,
      );

      expect(billboard.type, equals(ArNodeType.shelfBillboard));
      expect(billboard.label, equals("Organik Süt Reyonu"));
      expect(billboard.position.y, closeTo(0.75, 0.01)); // -1.35 default floor + 2.1 height
    });

    test('HitTest raycasting identifies intersected 3D nodes', () {
      final chest = ArNode3D(
        id: "chest_1",
        type: ArNodeType.chest,
        position: Vector3(0, 0, 3.0),
      );

      final rayOrigin = Vector3(0, 0, 0);
      final rayDirection = Vector3(0, 0, 1.0); // Directly facing chest

      final hit = nativeService.hitTest(rayOrigin, rayDirection, [chest]);
      expect(hit, isNotNull);
      expect(hit!.id, equals("chest_1"));
    });
  });

  group('ArNavigationProvider State & Fallback Tests', () {
    test('Gracefully falls back to canvasSimulation when hardware is unsupported', () async {
      final unsupportedService = NativeArNavigationService(hardwareSupportedOverride: false);
      final provider = ArNavigationProvider(arService: unsupportedService);

      await provider.initializeAR();
      expect(provider.isHardwareSupported, isFalse);
      expect(provider.renderMode, equals(ArRenderMode.canvasSimulation));
    });

    test('Defaults to nativeSensors when hardware is supported and allows manual toggling', () async {
      final supportedService = NativeArNavigationService(hardwareSupportedOverride: true);
      final provider = ArNavigationProvider(arService: supportedService);

      await provider.initializeAR();
      expect(provider.isHardwareSupported, isTrue);
      expect(provider.renderMode, equals(ArRenderMode.nativeSensors));

      // User manually switches to 2D Canvas simulation mode
      provider.toggleRenderMode();
      expect(provider.renderMode, equals(ArRenderMode.canvasSimulation));

      // User switches back to native sensor AR mode
      provider.toggleRenderMode();
      expect(provider.renderMode, equals(ArRenderMode.nativeSensors));
    });

    test('Plane detection updates floor altitude and regenerates 3D nodes', () async {
      final service = MockArNavigationService();
      final provider = ArNavigationProvider(arService: service);

      provider.setPath([const Point<int>(0, 0), const Point<int>(0, 2)], "Kahve Reyonu", true);
      expect(provider.active3DNodes.length, equals(2));
      expect(provider.shelfBillboardNode, isNotNull);

      // LiDAR detects floor at -1.45m
      provider.onPlaneDetected(-1.45);
      expect(provider.isPlaneCalibrated, isTrue);
      expect(provider.floorAltitude, closeTo(-1.45, 0.001));
    });

    test('handleScreenTap hits and claims interactive 3D gift chest', () async {
      final service = MockArNavigationService();
      final provider = ArNavigationProvider(arService: service);

      provider.setPath([
        const Point<int>(0, 0),
        const Point<int>(0, 1),
        const Point<int>(0, 2),
        const Point<int>(0, 3),
      ], "Hedef", true);

      await provider.calibrateWithQR("scan_go_anchor_sube1_0_0_0", true);

      // Simulate steps to index 2 which triggers the chest
      provider.simulateStep(true);
      provider.simulateStep(true);

      expect(provider.hasChest, isTrue);
      expect(provider.chest3DNode, isNotNull);

      // Tap on chest
      final chestPos = provider.chest3DNode!.position;
      final rayDir = Vector3(chestPos.x, chestPos.y, chestPos.z)..normalize();
      final hit = provider.handleScreenTap(Vector3.zero(), rayDir);

      expect(hit, isNotNull);
      expect(hit!.type, equals(ArNodeType.chest));
      expect(provider.chestClaimed, isTrue);
      expect(provider.hasChest, isFalse);
    });
  });
}
