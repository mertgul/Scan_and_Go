import 'package:flutter/services.dart';

/// Centralized safe Haptic Feedback utility for Scan & Go.
/// Gracefully handles unsupported platforms or test environments.
abstract class AppHaptics {
  /// Successful barcode scan / primary confirmation
  static Future<void> scanSuccess() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Success celebration or verification completion
  static Future<void> success() => scanSuccess();

  /// Critical error, discrepancy detected, or rejected action
  static Future<void> error() => warning();

  /// Terazi, şarküteri veya ağır ürünler için ayırt edici çift tıklama titreşimi
  static Future<void> heavyProductScan() async {
    try {
      await HapticFeedback.mediumImpact();
      await Future.delayed(const Duration(milliseconds: 90));
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Ürün tipine göre özelleşmiş dinamik dokunsal geri bildirim:
  /// - Normal ürün: Hafif/orta tık
  /// - Terazi / tartılı ürün: Çift tık (heavyProductScan)
  /// - Güvenlik etiketli / yaş kısıtlı ürün: Ağır uyarı titreşimi (warning)
  static Future<void> scanForProductType({
    bool isWeighted = false,
    bool isRestricted = false,
  }) async {
    if (isRestricted) {
      await warning();
    } else if (isWeighted) {
      await heavyProductScan();
    } else {
      await scanSuccess();
    }
  }

  /// Button tap, quantity increment/decrement, cart add
  static Future<void> buttonTap() async {
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// Warning, security tag, age verification required, or balance error
  static Future<void> warning() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Tab switch, filter toggle, chip selection
  static Future<void> selection() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }
}
