import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/services/ble_beacon_service.dart';

void main() {
  group('BleBeaconService Indoor Positioning Tests', () {
    test('calculateDistance calculates physically correct distance from RSSI and TxPower', () {
      // Sinyal gücü TxPower (-59 dBm) ile tam eşleştiğinde 1.0 metre olmalıdır
      final distance1m = BleBeaconService.calculateDistance(-59, -59);
      expect(distance1m, equals(1.0));

      // Güçlü sinyal (-45 dBm > -59 dBm) 1 metreden daha yakın olmalıdır
      final distanceClose = BleBeaconService.calculateDistance(-45, -59);
      expect(distanceClose < 1.0, isTrue);

      // Zayıf sinyal (-80 dBm) 1 metreden belirgin biçimde daha uzak olmalıdır
      final distanceFar = BleBeaconService.calculateDistance(-80, -59);
      expect(distanceFar > 1.0, isTrue);
    });

    test('calculateProximity classifies immediate, near and far bands accurately', () {
      expect(BleBeaconService.calculateProximity(0.3), equals(BeaconProximity.immediate));
      expect(BleBeaconService.calculateProximity(0.5), equals(BeaconProximity.immediate));
      expect(BleBeaconService.calculateProximity(1.8), equals(BeaconProximity.near));
      expect(BleBeaconService.calculateProximity(3.0), equals(BeaconProximity.near));
      expect(BleBeaconService.calculateProximity(4.5), equals(BeaconProximity.far));
      expect(BleBeaconService.calculateProximity(-1.0), equals(BeaconProximity.unknown));
    });

    test('emitMockAisle broadcasts DetectedBeaconAisle event over aisleStream', () async {
      final service = BleBeaconService.instance;
      final testBeacon = service.knownBeacons.first;

      expectLater(
        service.aisleStream,
        emits(predicate<DetectedBeaconAisle>((event) {
          return event.beacon.uuid == testBeacon.uuid &&
              event.beacon.aisleCategory == 'Produce' &&
              event.rssi == -52 &&
              event.proximity == BeaconProximity.immediate;
        })),
      );

      service.emitMockAisle(testBeacon, -52);
    });
  });
}
