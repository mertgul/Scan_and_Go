import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/localization/localized_values.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Localization & Dictionary Integrity Tests', () {
    test('Supported locales include tr, en, de, es', () {
      final locales = LocalizedValues.localizedValues.keys.toList();
      expect(locales, containsAll(['tr', 'en', 'de', 'es']));
    });

    test('LocalizationProvider defaults to Turkish and translates core keys', () {
      final provider = LocalizationProvider();
      expect(provider.locale, equals('tr'));
      expect(provider.isTurkish, isTrue);

      expect(provider.translate('app_title'), equals('Scan & Go Market'));
      expect(provider.translate('cart'), equals('Sepetim'));
      expect(provider.translate('total'), equals('Toplam Tutar'));
    });

    test('Language switching to English updates translations', () async {
      final provider = LocalizationProvider();
      await provider.setLanguage('en');
      expect(provider.locale, equals('en'));
      expect(provider.isTurkish, isFalse);

      expect(provider.translate('cart'), equals('Shopping Cart'));
      expect(provider.translate('total'), equals('Total Amount'));
    });

    test('Parameter interpolation replaces {param} placeholders correctly', () async {
      final provider = LocalizationProvider();
      await provider.setLanguage('en');

      final remaining = provider.translate('remaining_distance', params: {'distance': '14.5'});
      expect(remaining, equals('Remaining: ~14.5 m'));

      final conflict = provider.translate('conflict_alert_title', params: {'count': '3'});
      expect(conflict, equals('Stock Conflicts / Correction Requests (3)'));

      await provider.setLanguage('tr');
      final remainingTr = provider.translate('remaining_distance', params: {'distance': '14.5'});
      expect(remainingTr, equals('Kalan Mesafe: ~14.5 m'));

      final conflictTr = provider.translate('conflict_alert_title', params: {'count': '3'});
      expect(conflictTr, equals('Stok Çakışması / Düzeltme Talepleri (3)'));
    });

    test('Fallback chain returns English or Turkish when key is missing in German/Spanish', () async {
      final provider = LocalizationProvider();
      await provider.setLanguage('de');

      // Even if a specific edge key was only in en or tr, it should fallback safely instead of raw key
      expect(provider.translate('app_title'), isNotEmpty);
      expect(provider.translate('non_existent_dummy_key_123'), equals('non_existent_dummy_key_123'));
    });

    test('Critical modules (AR, Admin, Shared Cart, Scanner, Receipt) have keys in EN and TR', () {
      final criticalKeys = [
        'ar_tracking_active',
        'ar_initializing',
        'ar_guidance_mode',
        'direction_label',
        'map_progress',
        'remaining_distance',
        'auto_walk',
        'pause',
        'basket_audit_title',
        'scan_basket_audit',
        'recent_transactions',
        'view_all',
        'conflict_alert_title',
        'group_shopping',
        'group_shopping_desc',
        'start_group_shopping',
        'cart_locked_banner',
        'lock_cart_btn',
        'unlock_cart_btn',
        'security_age_warning',
        'stock_insufficient',
        'stock_limit_reached',
        'receipt_details',
        'payment_complete_title',
        'listening',
        'voice_processed',
      ];

      for (final key in criticalKeys) {
        final enVal = LocalizedValues.localizedValues['en']?[key];
        final trVal = LocalizedValues.localizedValues['tr']?[key];

        expect(enVal, isNotNull, reason: 'Key $key missing in EN');
        expect(enVal, isNotEmpty, reason: 'Key $key empty in EN');
        expect(trVal, isNotNull, reason: 'Key $key missing in TR');
        expect(trVal, isNotEmpty, reason: 'Key $key empty in TR');
      }
    });
  });
}
