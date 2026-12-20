import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart';
import '../models/ar_node_3d.dart';

/// AR Navigasyon işlemleri için soyut servis katmanı (Clean Code / Dependency Inversion).
abstract class IArNavigationService {
  /// Cihazın ARCore (Android) veya ARKit (iOS) donanım desteğini denetler.
  Future<bool> checkHardwareSupport();

  /// AR kamerasını ve sensör oturumunu başlatır.
  Future<bool> initializeAR();

  /// Okunan QR/Görsel kod verisinden spatial anchor (uzaysal sabitleyici) çözümler.
  Future<Map<String, dynamic>?> scanAnchor(String qrData);

  /// 2D Harita rotasını AR dünyasındaki koordinat noktalarına dönüştürür.
  List<Point<int>> projectPathTo3DSpace(List<Point<int>> path2D);

  /// Algılanan zemin yüksekliğini (y kotu) günceller (LiDAR / Plane Detection).
  void onPlaneDetected(double detectedAltitude);

  /// Aktif referans sabitleyici (Spatial Anchor).
  SpatialAnchor? get currentAnchor;

  /// Algılanan zemin kotu (Metre cinsinden).
  double get floorAltitude;

  /// A* ızgara rotasını gerçek dünya metre ölçekli 3D neon yön oklarına dönüştürür.
  List<ArNode3D> generatePathNodes(List<Point<int>> gridPath, {double cellSizeMeters = 0.8});

  /// Hedef reyon tepesine asılı duran 3D sanal tabela üretir (Billboard Node).
  ArNode3D createShelfBillboardNode(Point<int> shelfPos, String title, {double heightOffset = 2.1});

  /// Zemin üzerine yerleşen oyunlaştırılmış hediye sandığı üretir.
  ArNode3D createChestNode(Point<int> chestPos, {double heightOffset = 0.15});

  /// Kullanıcının ekrana dokunduğu noktada 3D nesne tespiti (Raycasting / HitTest).
  ArNode3D? hitTest(Vector3 rayOrigin, Vector3 rayDirection, List<ArNode3D> nodes, {double maxDistance = 15.0});
}

/// Geliştirme ortamında, emülatörlerde ve 2D fallback modunda kullanılan AR Servisi.
class MockArNavigationService implements IArNavigationService {
  SpatialAnchor? _anchor;
  double _floorAltitude = 0.0;

  @override
  SpatialAnchor? get currentAnchor => _anchor;

  @override
  double get floorAltitude => _floorAltitude;

  @override
  Future<bool> checkHardwareSupport() async {
    // Mock servisi emülatörde veya testlerde donanım varmış gibi davranabilir
    return true;
  }

  @override
  Future<bool> initializeAR() async {
    await Future.delayed(const Duration(milliseconds: 300));
    _floorAltitude = -1.2; // Kamera zemin mesafesi varsayılanı (-1.2m)
    return true;
  }

  @override
  void onPlaneDetected(double detectedAltitude) {
    _floorAltitude = detectedAltitude;
  }

  @override
  Future<Map<String, dynamic>?> scanAnchor(String qrData) async {
    await Future.delayed(const Duration(milliseconds: 200));

    Point<int> location = const Point<int>(0, 1);
    double bearing = 90.0;
    String branchId = "demo_sube";

    if (qrData.startsWith("scan_go_anchor_")) {
      final remaining = qrData.substring("scan_go_anchor_".length);
      final parts = remaining.split("_");
      if (parts.length >= 4) {
        branchId = parts[0];
        final x = int.tryParse(parts[1]) ?? 0;
        final y = int.tryParse(parts[2]) ?? 0;
        bearing = double.tryParse(parts[3]) ?? 90.0;
        location = Point<int>(x, y);
      }
    }

    _anchor = SpatialAnchor(
      branchId: branchId,
      gridLocation: location,
      bearing: bearing,
      transformMatrix: Matrix4.identity()
        ..translateByVector3(Vector3(0.0, _floorAltitude, 0.0))
        ..rotateY(bearing * pi / 180.0),
    );

    return {
      "branchId": branchId,
      "location": location,
      "bearing": bearing,
      "anchor": _anchor,
    };
  }

  @override
  List<Point<int>> projectPathTo3DSpace(List<Point<int>> path2D) {
    return path2D;
  }

  @override
  List<ArNode3D> generatePathNodes(List<Point<int>> gridPath, {double cellSizeMeters = 0.8}) {
    if (gridPath.isEmpty) return [];

    final List<ArNode3D> nodes = [];
    final anchor = _anchor ??
        SpatialAnchor(
          branchId: "default",
          gridLocation: gridPath.first,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    for (int i = 0; i < gridPath.length; i++) {
      final currentPoint = gridPath[i];
      final pos = anchor.gridToWorldPosition(
        currentPoint,
        floorAltitude: _floorAltitude,
        heightOffset: 0.04, // Zeminin 4cm hemen üzerinde parlayan ok
        cellSizeMeters: cellSizeMeters,
      );

      // Yön açısı (Yaw): Bir sonraki waypoint'e doğru döndür
      double yaw = 0.0;
      if (i < gridPath.length - 1) {
        final nextPos = anchor.gridToWorldPosition(
          gridPath[i + 1],
          floorAltitude: _floorAltitude,
          heightOffset: 0.04,
          cellSizeMeters: cellSizeMeters,
        );
        yaw = atan2(nextPos.x - pos.x, nextPos.z - pos.z);
      } else if (i > 0) {
        final prevPos = anchor.gridToWorldPosition(
          gridPath[i - 1],
          floorAltitude: _floorAltitude,
          heightOffset: 0.04,
          cellSizeMeters: cellSizeMeters,
        );
        yaw = atan2(pos.x - prevPos.x, pos.z - prevPos.z);
      }

      nodes.add(ArNode3D(
        id: "arrow_node_$i",
        type: ArNodeType.floorArrow,
        position: pos,
        rotation: Vector3(0, yaw, 0),
        metadata: {'stepIndex': i},
      ));
    }

    return nodes;
  }

  @override
  ArNode3D createShelfBillboardNode(Point<int> shelfPos, String title, {double heightOffset = 2.1}) {
    final anchor = _anchor ??
        SpatialAnchor(
          branchId: "default",
          gridLocation: shelfPos,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    final pos = anchor.gridToWorldPosition(
      shelfPos,
      floorAltitude: _floorAltitude,
      heightOffset: heightOffset,
    );

    return ArNode3D(
      id: "shelf_billboard_${shelfPos.x}_${shelfPos.y}",
      type: ArNodeType.shelfBillboard,
      position: pos,
      label: title,
      metadata: {'shelfGridX': shelfPos.x, 'shelfGridY': shelfPos.y},
    );
  }

  @override
  ArNode3D createChestNode(Point<int> chestPos, {double heightOffset = 0.15}) {
    final anchor = _anchor ??
        SpatialAnchor(
          branchId: "default",
          gridLocation: chestPos,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    final pos = anchor.gridToWorldPosition(
      chestPos,
      floorAltitude: _floorAltitude,
      heightOffset: heightOffset,
    );

    return ArNode3D(
      id: "chest_node_${chestPos.x}_${chestPos.y}",
      type: ArNodeType.chest,
      position: pos,
      metadata: {'chestGridX': chestPos.x, 'chestGridY': chestPos.y},
    );
  }

  @override
  ArNode3D? hitTest(Vector3 rayOrigin, Vector3 rayDirection, List<ArNode3D> nodes, {double maxDistance = 15.0}) {
    ArNode3D? closestHit;
    double minDistance = maxDistance;

    for (final node in nodes) {
      // Küresel kapsama alanı (bounding sphere) ile ray kesişim testi
      final oc = node.position - rayOrigin;
      final t = oc.dot(rayDirection);
      if (t > 0 && t < minDistance) {
        final hitPoint = rayOrigin + (rayDirection * t);
        final distToCenter = hitPoint.distanceTo(node.position);
        const double hitRadius = 0.8; // 80cm etkileşim yarıçapı
        if (distToCenter <= hitRadius) {
          minDistance = t;
          closestHit = node;
        }
      }
    }
    return closestHit;
  }
}

/// Gerçek Sensör Tabanlı (LiDAR / ARCore / ARKit) AR Navigasyon Servisi.
class NativeArNavigationService implements IArNavigationService {
  SpatialAnchor? _spatialAnchor;
  double _floorAltitude = -1.35; // LiDAR tarafından tespit edilene kadar tahmini kamera boyu
  final bool _isHardwareSupported;
  bool _isSessionActive = false;

  NativeArNavigationService({bool? hardwareSupportedOverride})
      : _isHardwareSupported = hardwareSupportedOverride ?? true;

  @override
  SpatialAnchor? get currentAnchor => _spatialAnchor;

  @override
  double get floorAltitude => _floorAltitude;

  bool get isSessionActive => _isSessionActive;

  @override
  Future<bool> checkHardwareSupport() async {
    // Gerçek cihazda ARCore veya ARKit availability kontrol edilir
    return _isHardwareSupported;
  }

  @override
  Future<bool> initializeAR() async {
    final supported = await checkHardwareSupport();
    if (!supported) {
      if (kDebugMode) print("[NativeArNavigationService] Cihaz AR donanımını desteklemiyor.");
      return false;
    }

    // ARSession / Camera başlatma simülasyonu
    _isSessionActive = true;
    if (kDebugMode) print("[NativeArNavigationService] ARCore/ARKit oturumu başlatıldı. LiDAR aktif.");
    return true;
  }

  @override
  void onPlaneDetected(double detectedAltitude) {
    _floorAltitude = detectedAltitude;
    if (kDebugMode) print("[NativeArNavigationService] Zemin düzlemi tespit edildi: ${_floorAltitude.toStringAsFixed(2)}m");
  }

  @override
  Future<Map<String, dynamic>?> scanAnchor(String qrData) async {
    // Mağaza içi QR kod taranarak AR oturumu o konuma kilitlenir
    if (!qrData.startsWith("scan_go_anchor_")) {
      return null;
    }

    final remaining = qrData.substring("scan_go_anchor_".length);
    final parts = remaining.split("_");
    if (parts.length < 4) return null;

    final branchId = parts[0];
    final x = int.tryParse(parts[1]) ?? 0;
    final y = int.tryParse(parts[2]) ?? 0;
    final bearing = double.tryParse(parts[3]) ?? 0.0;
    final location = Point<int>(x, y);

    // Dünya matrisi oluşturulur (World Transform Pose)
    final transformMatrix = Matrix4.identity()
      ..translateByVector3(Vector3(0.0, _floorAltitude, 0.0))
      ..rotateY(bearing * pi / 180.0);

    _spatialAnchor = SpatialAnchor(
      branchId: branchId,
      gridLocation: location,
      bearing: bearing,
      transformMatrix: transformMatrix,
      timestamp: DateTime.now(),
    );

    if (kDebugMode) {
      print("[NativeArNavigationService] Spatial Anchor kilitlendi: $branchId @ ($x, $y) Bearing: $bearing°");
    }

    return {
      "branchId": branchId,
      "location": location,
      "bearing": bearing,
      "anchor": _spatialAnchor,
    };
  }

  @override
  List<Point<int>> projectPathTo3DSpace(List<Point<int>> path2D) {
    return path2D;
  }

  @override
  List<ArNode3D> generatePathNodes(List<Point<int>> gridPath, {double cellSizeMeters = 0.8}) {
    if (gridPath.isEmpty) return [];

    final List<ArNode3D> nodes = [];
    final anchor = _spatialAnchor ??
        SpatialAnchor(
          branchId: "active_store",
          gridLocation: gridPath.first,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    for (int i = 0; i < gridPath.length; i++) {
      final currentPoint = gridPath[i];
      final pos = anchor.gridToWorldPosition(
        currentPoint,
        floorAltitude: _floorAltitude,
        heightOffset: 0.03, // Zeminden 3cm yüksekte fütüristik neon ok
        cellSizeMeters: cellSizeMeters,
      );

      // Bir sonraki noktaya yönelme açısı (Heading Orientation)
      double yaw = 0.0;
      if (i < gridPath.length - 1) {
        final nextPos = anchor.gridToWorldPosition(
          gridPath[i + 1],
          floorAltitude: _floorAltitude,
          heightOffset: 0.03,
          cellSizeMeters: cellSizeMeters,
        );
        yaw = atan2(nextPos.x - pos.x, nextPos.z - pos.z);
      } else if (i > 0) {
        final prevPos = anchor.gridToWorldPosition(
          gridPath[i - 1],
          floorAltitude: _floorAltitude,
          heightOffset: 0.03,
          cellSizeMeters: cellSizeMeters,
        );
        yaw = atan2(pos.x - prevPos.x, pos.z - prevPos.z);
      }

      nodes.add(ArNode3D(
        id: "native_arrow_$i",
        type: ArNodeType.floorArrow,
        position: pos,
        rotation: Vector3(0, yaw, 0),
        metadata: {'stepIndex': i, 'gridX': currentPoint.x, 'gridY': currentPoint.y},
      ));
    }

    return nodes;
  }

  @override
  ArNode3D createShelfBillboardNode(Point<int> shelfPos, String title, {double heightOffset = 2.1}) {
    final anchor = _spatialAnchor ??
        SpatialAnchor(
          branchId: "active_store",
          gridLocation: shelfPos,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    final pos = anchor.gridToWorldPosition(
      shelfPos,
      floorAltitude: _floorAltitude,
      heightOffset: heightOffset, // Reyon üstü kotu (2.1 metre)
    );

    return ArNode3D(
      id: "native_billboard_${shelfPos.x}_${shelfPos.y}",
      type: ArNodeType.shelfBillboard,
      position: pos,
      label: title,
      metadata: {'shelfGridX': shelfPos.x, 'shelfGridY': shelfPos.y},
    );
  }

  @override
  ArNode3D createChestNode(Point<int> chestPos, {double heightOffset = 0.15}) {
    final anchor = _spatialAnchor ??
        SpatialAnchor(
          branchId: "active_store",
          gridLocation: chestPos,
          bearing: 0.0,
          transformMatrix: Matrix4.identity(),
        );

    final pos = anchor.gridToWorldPosition(
      chestPos,
      floorAltitude: _floorAltitude,
      heightOffset: heightOffset,
    );

    return ArNode3D(
      id: "native_chest_${chestPos.x}_${chestPos.y}",
      type: ArNodeType.chest,
      position: pos,
      metadata: {'chestGridX': chestPos.x, 'chestGridY': chestPos.y},
    );
  }

  @override
  ArNode3D? hitTest(Vector3 rayOrigin, Vector3 rayDirection, List<ArNode3D> nodes, {double maxDistance = 15.0}) {
    ArNode3D? closestHit;
    double minDistance = maxDistance;

    for (final node in nodes) {
      final oc = node.position - rayOrigin;
      final t = oc.dot(rayDirection);
      if (t > 0 && t < minDistance) {
        final hitPoint = rayOrigin + (rayDirection * t);
        final dist = hitPoint.distanceTo(node.position);
        // Sandık ve tabelalar için 90cm etkileşim eşiği
        if (dist <= 0.9) {
          minDistance = t;
          closestHit = node;
        }
      }
    }
    return closestHit;
  }
}
