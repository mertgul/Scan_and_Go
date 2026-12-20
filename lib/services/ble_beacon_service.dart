import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';

enum BeaconProximity {
  immediate, // < 0.5 metre
  near,      // 0.5 - 3.0 metre
  far,       // > 3.0 metre
  unknown
}

class StoreBeacon {
  final String uuid;
  final int major;
  final int minor;
  final String aisleName;
  final String aisleCategory;
  final int gridX;
  final int gridY;
  final int txPower;

  const StoreBeacon({
    required this.uuid,
    required this.major,
    required this.minor,
    required this.aisleName,
    required this.aisleCategory,
    required this.gridX,
    required this.gridY,
    this.txPower = -59,
  });

  String get id => '$uuid:$major:$minor';
}

class DetectedBeaconAisle {
  final StoreBeacon beacon;
  final int rssi;
  final double distanceMeters;
  final BeaconProximity proximity;
  final DateTime timestamp;

  DetectedBeaconAisle({
    required this.beacon,
    required this.rssi,
    required this.distanceMeters,
    required this.proximity,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Mağaza içi BLE (Bluetooth Low Energy / iBeacon / Eddystone)
/// İç Mekan Mikro-Konumlandırma ve Otomatik Reyon Algılama Servisi.
class BleBeaconService {
  static final BleBeaconService _instance = BleBeaconService._internal();
  static BleBeaconService get instance => _instance;

  BleBeaconService._internal();

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  final StreamController<DetectedBeaconAisle> _aisleStreamController =
      StreamController<DetectedBeaconAisle>.broadcast();

  Stream<DetectedBeaconAisle> get aisleStream => _aisleStreamController.stream;

  DetectedBeaconAisle? _currentAisle;
  DetectedBeaconAisle? get currentAisle => _currentAisle;

  Timer? _simulationTimer;

  // Bilinen mağaza reyon beacon veritabanı (Varsayılan şablon)
  final List<StoreBeacon> _knownBeacons = [
    const StoreBeacon(
      uuid: 'FDA50693-A4E2-4FB1-AFCF-C6EB07647825',
      major: 100,
      minor: 1,
      aisleName: 'Reyon 1 - Manav & Taze Meyve/Sebze',
      aisleCategory: 'Produce',
      gridX: 1,
      gridY: 3,
    ),
    const StoreBeacon(
      uuid: 'FDA50693-A4E2-4FB1-AFCF-C6EB07647825',
      major: 100,
      minor: 2,
      aisleName: 'Reyon 2 - Fırın & Unlu Mamüller',
      aisleCategory: 'Bakery',
      gridX: 2,
      gridY: 4,
    ),
    const StoreBeacon(
      uuid: 'FDA50693-A4E2-4FB1-AFCF-C6EB07647825',
      major: 100,
      minor: 3,
      aisleName: 'Reyon 3 - İçecekler & Soğuk Meşrubat',
      aisleCategory: 'Beverages',
      gridX: 4,
      gridY: 2,
    ),
    const StoreBeacon(
      uuid: 'FDA50693-A4E2-4FB1-AFCF-C6EB07647825',
      major: 100,
      minor: 4,
      aisleName: 'Reyon 4 - Atıştırmalık & Çikolata',
      aisleCategory: 'Snacks',
      gridX: 3,
      gridY: 1,
    ),
    const StoreBeacon(
      uuid: 'FDA50693-A4E2-4FB1-AFCF-C6EB07647825',
      major: 100,
      minor: 5,
      aisleName: 'Çıkış Kapısı & Self-Checkout Turnikeleri',
      aisleCategory: 'Turnstiles',
      gridX: 0,
      gridY: 0,
    ),
  ];

  List<StoreBeacon> get knownBeacons => List.unmodifiable(_knownBeacons);

  /// Logaritmik Sinyal Kaybı (Log-Distance Path Loss) Modeli ile Metre Cinsinden Mesafe Tahmini:
  /// Distance = 10 ^ ((TxPower - RSSI) / (10 * n))
  /// n: Çevresel sinyal sönümleme katsayısı (Süpermarket raf ortamında 2.0 - 2.5 arası)
  static double calculateDistance(int rssi, int txPower, {double pathLossExponent = 2.2}) {
    if (rssi == 0) return -1.0;
    final ratio = (txPower - rssi) / (10 * pathLossExponent);
    final distance = pow(10, ratio).toDouble();
    return double.parse(distance.toStringAsFixed(2));
  }

  /// Mesafeye göre iBeacon yakınlık seviyesini (Proximity) sınıflandırır.
  static BeaconProximity calculateProximity(double distanceMeters) {
    if (distanceMeters < 0) return BeaconProximity.unknown;
    if (distanceMeters <= 0.5) return BeaconProximity.immediate;
    if (distanceMeters <= 3.0) return BeaconProximity.near;
    return BeaconProximity.far;
  }

  /// Gerçek veya simüle BLE Beacon tarama akışını başlatır.
  void startScanning({bool simulateInTesting = true}) {
    if (_isScanning) return;
    _isScanning = true;

    if (simulateInTesting) {
      _startSimulatedScan();
    }
  }

  void stopScanning() {
    _simulationTimer?.cancel();
    _simulationTimer = null;
    _isScanning = false;
  }

  void _startSimulatedScan() {
    _simulationTimer?.cancel();
    int beaconIndex = 0;

    _simulationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_isScanning) {
        timer.cancel();
        return;
      }

      final beacon = _knownBeacons[beaconIndex % _knownBeacons.length];
      beaconIndex++;

      // -55 dBm ile -75 dBm arası gerçekçi mağaza içi dalgalanma
      final random = Random();
      final mockRssi = -55 - random.nextInt(20);
      final dist = calculateDistance(mockRssi, beacon.txPower);
      final proximity = calculateProximity(dist);

      final detected = DetectedBeaconAisle(
        beacon: beacon,
        rssi: mockRssi,
        distanceMeters: dist,
        proximity: proximity,
      );

      _currentAisle = detected;
      _aisleStreamController.add(detected);
    });
  }

  /// Birim testlerinde manuel sahte beacon sinyali gönderme kancası
  @visibleForTesting
  void emitMockAisle(StoreBeacon beacon, int rssi) {
    final dist = calculateDistance(rssi, beacon.txPower);
    final proximity = calculateProximity(dist);

    final detected = DetectedBeaconAisle(
      beacon: beacon,
      rssi: rssi,
      distanceMeters: dist,
      proximity: proximity,
    );

    _currentAisle = detected;
    _aisleStreamController.add(detected);
  }

  void dispose() {
    stopScanning();
    _aisleStreamController.close();
  }
}
