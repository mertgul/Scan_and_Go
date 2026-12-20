import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BiometricService {
  static final LocalAuthentication _auth = LocalAuthentication();

  /// Checks if the device has biometric hardware and is capable of running it.
  static Future<bool> isBiometricsSupported() async {
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isSupported = await _auth.isDeviceSupported();
      return canCheck && isSupported;
    } catch (e) {
      return false;
    }
  }

  /// Triggers biometric prompt (Fingerprint or FaceID)
  static Future<bool> authenticate(String reason) async {
    try {
      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // fallback to passcode/pin if biometric not enrolled
        ),
      );
      return didAuthenticate;
    } on PlatformException catch (_) {
      return false;
    } catch (e) {
      return false;
    }
  }
}
