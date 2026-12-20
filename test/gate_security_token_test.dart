import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/core/config/app_environment.dart';
import 'package:scan_and_go/core/logging/telemetry_service.dart';
import 'package:scan_and_go/services/gate_security_token_service.dart';
import 'package:scan_and_go/services/server_checkout_service.dart';
import 'package:scan_and_go/services/system_config_service.dart';

void main() {
  setUp(() {
    AppEnvironment.resetForTesting(AppFlavor.dev);
    GateSecurityTokenService.clearConsumedNonces();
    ServerCheckoutService.mockConsumeGateTokenHandler = null;
  });

  tearDown(() {
    ServerCheckoutService.mockConsumeGateTokenHandler = null;
    AppEnvironment.resetForTesting(AppFlavor.dev);
  });

  group('GateSecurityTokenService Tests', () {
    test('Generates and verifies legitimate gate tokens', () {
      final token = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'SG-123456789',
        validDuration: const Duration(minutes: 5),
      );

      final result = GateSecurityTokenService.verifyGateToken(token, markAsConsumed: false);
      expect(result.isValid, isTrue);
      expect(result.statusPrefix, 'VERIFIED_EXIT');
      expect(result.receiptId, 'SG-123456789');
      expect(result.nonce, isNotNull);
    });

    test('Rejects tokens with tampered receiptId or payload', () {
      final token = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'SG-123456789',
      );

      // Maliciously modify receiptId without updating signature
      final tamperedToken = token.replaceAll('SG-123456789', 'SG-FAKE-HACK');
      final result = GateSecurityTokenService.verifyGateToken(tamperedToken);

      expect(result.isValid, isFalse);
      expect(result.status, GateTokenStatus.invalidSignature);
    });

    test('Replay Attack Prevention: Token cannot be consumed twice', () {
      final token = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'SG-REPLAY-TEST',
      );

      // First scan: Should be valid and marked as consumed
      final firstPass = GateSecurityTokenService.verifyGateToken(token, markAsConsumed: true);
      expect(firstPass.isValid, isTrue);

      // Second scan (replay attempt / screenshot): MUST BE REJECTED
      final secondPass = GateSecurityTokenService.verifyGateToken(token, markAsConsumed: true);
      expect(secondPass.isValid, isFalse);
      expect(secondPass.status, GateTokenStatus.alreadyConsumed);
    });

    test('Rejects expired tokens', () {
      final expiredToken = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'SG-EXPIRED',
        validDuration: const Duration(seconds: -10), // Expired 10 seconds ago
      );

      final result = GateSecurityTokenService.verifyGateToken(expiredToken);
      expect(result.isValid, isFalse);
      expect(result.status, GateTokenStatus.expired);
    });

    test('Rejects deprecated legacy V1 tokens without V2 HMAC signature', () {
      const legacyToken = 'VERIFIED_EXIT|SG-LEGACY|9999999999999|abcdef1234567890';

      final result = GateSecurityTokenService.verifyGateToken(legacyToken);
      expect(result.isValid, isFalse);
      expect(result.status, GateTokenStatus.malformedFormat);
    });

    test('Verifies 7-part official server SG_GATE_v2 token format and extracts expiry', () {
      SystemConfigService.instance.setKeyForTesting(gateKey: 'TEST_SERVER_GATE_SECRET');
      final now = DateTime.now().millisecondsSinceEpoch;
      final expiresAt = now + 120000;
      const receiptId = 'SG-SERVER-9001';
      const statusPrefix = 'VERIFIED_EXIT';
      const nonce = 'nc_server_test_1';
      final rawPayload = '$receiptId|$statusPrefix|$now|$expiresAt|$nonce';
      final sig16 = GateSecurityTokenService.calculateServerSignature(rawPayload);
      final serverQr = 'SG_GATE_v2|$rawPayload|$sig16';

      expect(GateSecurityTokenService.extractExpiryTimestamp(serverQr), equals(expiresAt));

      AppEnvironment.resetForTesting(AppFlavor.prod);
      final result = GateSecurityTokenService.verifyGateToken(serverQr, markAsConsumed: true);
      expect(result.isValid, isTrue);
      expect(result.receiptId, equals(receiptId));
      expect(result.statusPrefix, equals(statusPrefix));
      expect(result.expiry, equals(expiresAt));
    });

    test('Blocks client-side token generation and non-server tokens in Production', () {
      AppEnvironment.resetForTesting(AppFlavor.prod);
      expect(
        () => GateSecurityTokenService.generateGateToken(
          statusPrefix: 'VERIFIED_EXIT',
          receiptId: 'SG-PROD-BLOCK',
        ),
        throwsA(isA<StateError>()),
      );

      AppEnvironment.resetForTesting(AppFlavor.dev);
      final devToken = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'SG-DEV-ONLY',
      );
      AppEnvironment.resetForTesting(AppFlavor.prod);
      final prodValidation = GateSecurityTokenService.verifyGateToken(devToken);
      expect(prodValidation.isValid, isFalse);
      expect(prodValidation.status, GateTokenStatus.malformedFormat);
    });

    test('verifyGateTokenAsync enforces centralized consumeGateToken replay protection', () async {
      SystemConfigService.instance.setKeyForTesting(gateKey: 'TEST_CENTRAL_GATE_SECRET');
      final now = DateTime.now().millisecondsSinceEpoch;
      final expiresAt = now + 120000;
      const rawPayload = 'SG-CENTRAL-1|VERIFIED_EXIT';
      final fullPayload = '$rawPayload|$now|$expiresAt|nc_central_99';
      final sig16 = GateSecurityTokenService.calculateServerSignature(fullPayload);
      final serverQr = 'SG_GATE_v2|$fullPayload|$sig16';

      final consumedSet = <String>{};
      ServerCheckoutService.mockConsumeGateTokenHandler = (qr, markAsConsumed) async {
        final nonce = qr.split('|')[5];
        if (consumedSet.contains(nonce)) {
          return {
            'valid': false,
            'status': 'alreadyConsumed',
            'errorMessage': 'Merkezi Replay-Attack engellendi.',
          };
        }
        if (markAsConsumed) consumedSet.add(nonce);
        return {'valid': true, 'status': 'valid', 'nonce': nonce};
      };

      AppEnvironment.resetForTesting(AppFlavor.prod);
      final firstPass = await GateSecurityTokenService.verifyGateTokenAsync(serverQr);
      expect(firstPass.isValid, isTrue);

      final secondPass = await GateSecurityTokenService.verifyGateTokenAsync(serverQr);
      expect(secondPass.isValid, isFalse);
      expect(secondPass.status, GateTokenStatus.alreadyConsumed);
    });

    test('verifyGateTokenAsync fails closed in Production when consumeGateToken is unreachable', () async {
      SystemConfigService.instance.setKeyForTesting(gateKey: 'TEST_CENTRAL_GATE_SECRET');
      final now = DateTime.now().millisecondsSinceEpoch;
      final expiresAt = now + 120000;
      final fullPayload = 'SG-CENTRAL-2|VERIFIED_EXIT|$now|$expiresAt|nc_central_offline';
      final sig16 = GateSecurityTokenService.calculateServerSignature(fullPayload);
      final serverQr = 'SG_GATE_v2|$fullPayload|$sig16';

      ServerCheckoutService.mockConsumeGateTokenHandler = (_, _) async {
        throw Exception('Network unreachable');
      };

      AppEnvironment.resetForTesting(AppFlavor.prod);
      final res = await GateSecurityTokenService.verifyGateTokenAsync(serverQr);
      expect(res.isValid, isFalse);
    });

    test('TelemetryService redacts sensitive token and qrData metadata fields', () {
      TelemetryService.clearLogs();
      TelemetryService.logSecurity(
        'TestTag',
        'Token mismatch',
        metadata: {
          'qrData': 'SG_GATE_v2|secret|signature',
          'fcmToken': 'raw_fcm_secret_value',
          'receiptId': 'SG-OK-1',
        },
      );
      final lastLog = TelemetryService.logs.last;
      expect(lastLog.metadata?['qrData'], equals('[REDACTED]'));
      expect(lastLog.metadata?['fcmToken'], equals('[REDACTED]'));
      expect(lastLog.metadata?['receiptId'], equals('SG-OK-1'));
    });

    test('verifyGateTokenAsync delegates to server when staff device lacks master key in Production', () async {
      SystemConfigService.instance.setKeyForTesting(gateKey: '');
      final now = DateTime.now().millisecondsSinceEpoch;
      final expiresAt = now + 120000;
      final serverQr = 'SG_GATE_v2|SG-STAFF-1|VERIFIED_EXIT|$now|$expiresAt|nc_staff_1|sig_checked_on_srv';

      bool serverCalled = false;
      ServerCheckoutService.mockConsumeGateTokenHandler = (qr, markAsConsumed) async {
        serverCalled = true;
        return {'valid': true, 'status': 'valid', 'nonce': 'nc_staff_1'};
      };

      AppEnvironment.resetForTesting(AppFlavor.prod);
      final res = await GateSecurityTokenService.verifyGateTokenAsync(serverQr);
      expect(serverCalled, isTrue);
      expect(res.isValid, isTrue);
    });
  });
}
