import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/services/system_config_service.dart';
import 'package:scan_and_go/services/gate_security_token_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SystemConfigService & GateSecurityTokenService Dynamic Keys Tests', () {
    final configService = SystemConfigService.instance;

    test('SystemConfigService generates random non-static key when uninitialized', () {
      final key = configService.gateMasterSecretKey;
      expect(key, isNotEmpty);
      expect(key, startsWith('SG_LOCAL_'));
      expect(key.length, greaterThan(40));
    });

    test('GateSecurityTokenService generates and validates tokens with dynamic key', () {
      configService.setKeyForTesting(gateKey: 'DYNAMIC_TEST_KEY_12345');

      final token = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'REC-TEST-999',
        validDuration: const Duration(minutes: 5),
      );

      expect(token, startsWith('VERIFIED_EXIT|REC-TEST-999'));

      final validation = GateSecurityTokenService.verifyGateToken(token, markAsConsumed: false);
      expect(validation.isValid, isTrue);
      expect(validation.receiptId, equals('REC-TEST-999'));
    });

    test('GateSecurityTokenService rejects token if master key is rotated on backend', () {
      // 1. Anahtar KEY_A iken token üret
      configService.setKeyForTesting(gateKey: 'SECRET_KEY_VERSION_A');
      final token = GateSecurityTokenService.generateGateToken(
        statusPrefix: 'VERIFIED_EXIT',
        receiptId: 'REC-ROTATION-001',
      );

      // 2. Admin panelinden anahtar KEY_B olarak güncellendiğinde eski token geçersiz olmalıdır
      configService.setKeyForTesting(gateKey: 'SECRET_KEY_VERSION_B');
      final validation = GateSecurityTokenService.verifyGateToken(token, markAsConsumed: false);

      expect(validation.isValid, isFalse);
      expect(validation.status, equals(GateTokenStatus.invalidSignature));
    });
  });
}
