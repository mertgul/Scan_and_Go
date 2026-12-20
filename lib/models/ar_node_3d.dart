import 'dart:math';
import 'package:vector_math/vector_math_64.dart';

/// AR Dünyasındaki 3D Nesne Tipleri
enum ArNodeType {
  /// Zemine çivilenen neon yön oku
  floorArrow,

  /// Reyon üstünde havada asılı duran sanal tabela
  shelfBillboard,

  /// Zemin üstünde duran oyunlaştırılmış hediye/kupon sandığı
  chest,

  /// Yol ayrımı veya hedef waypoint pini
  waypoint,
}

/// 3D AR Uzayındaki Bir Düğümü (Node) Temsil Eden Model
class ArNode3D {
  final String id;
  final ArNodeType type;
  Vector3 position;
  Vector3 rotation; // Euler açıları (roll, pitch, yaw) radyan cinsinden
  Vector3 scale;
  final String? label;
  final Map<String, dynamic> metadata;

  ArNode3D({
    required this.id,
    required this.type,
    required this.position,
    Vector3? rotation,
    Vector3? scale,
    this.label,
    this.metadata = const {},
  })  : rotation = rotation ?? Vector3.zero(),
        scale = scale ?? Vector3(1.0, 1.0, 1.0);

  /// Billboard etkisi: Düğümün rotasyonunu kullanıcının kamera pozisyonuna yönlendirir.
  void lookAt(Vector3 cameraPosition) {
    final direction = (cameraPosition - position)..y = 0; // Y eksenini kilitle (dik dursun)
    if (direction.length2 > 0.0001) {
      direction.normalize();
      final yaw = atan2(direction.x, direction.z);
      rotation = Vector3(0, yaw, 0);
    }
  }

  /// Kameraya olan Öklid mesafesini hesaplar (Metre cinsinden).
  double distanceTo(Vector3 cameraPosition) {
    return position.distanceTo(cameraPosition);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'position': [position.x, position.y, position.z],
      'rotation': [rotation.x, rotation.y, rotation.z],
      'scale': [scale.x, scale.y, scale.z],
      'label': label,
      'metadata': metadata,
    };
  }
}

/// Fiziksel mağaza referans noktası (Spatial Anchor)
class SpatialAnchor {
  final String branchId;
  final Point<int> gridLocation;
  final double bearing; // Derece cinsinden pusula/yön açısı
  final Matrix4 transformMatrix;
  final DateTime timestamp;

  SpatialAnchor({
    required this.branchId,
    required this.gridLocation,
    required this.bearing,
    required this.transformMatrix,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  /// 2D grid noktasını (x, y) bu anchor'a göre yerel 3D dünya koordinatına dönüştürür.
  Vector3 gridToWorldPosition(
    Point<int> gridPoint, {
    double floorAltitude = 0.0,
    double heightOffset = 0.0,
    double cellSizeMeters = 0.8,
  }) {
    // Anchor grid merkezine göre bağıl mesafe
    final double dx = (gridPoint.x - gridLocation.x) * cellSizeMeters;
    final double dz = (gridPoint.y - gridLocation.y) * cellSizeMeters;

    // Anchor yön açısına göre rotasyon (Dereceden radyana)
    final double rad = bearing * pi / 180.0;
    final double worldX = dx * cos(rad) - dz * sin(rad);
    final double worldZ = dx * sin(rad) + dz * cos(rad);
    final double worldY = floorAltitude + heightOffset;

    return Vector3(worldX, worldY, worldZ);
  }
}
