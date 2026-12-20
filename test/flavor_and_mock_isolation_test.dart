import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/core/config/app_environment.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/scanner/widgets/mock_scanner_helper.dart';
import 'package:scan_and_go/data/datasources/local/local_storage_engine.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageEngine.initialize();
  });

  group('Build Flavors & Mock Isolation Tests', () {
    test('AppEnvironment correctly configures flags for Dev flavor', () {
      AppEnvironment.resetForTesting(AppFlavor.dev);

      expect(AppEnvironment.isDevelopment, isTrue);
      expect(AppEnvironment.isStaging, isFalse);
      expect(AppEnvironment.isProduction, isFalse);
      expect(AppEnvironment.appName, 'Scan & Go (Dev)');
      expect(AppEnvironment.isMockEnabled, isTrue);
      expect(AppEnvironment.allowMockAuth, isTrue);
      expect(AppEnvironment.showQuickTestChips, isTrue);
    });

    test('AppEnvironment correctly configures flags for Staging flavor', () {
      AppEnvironment.resetForTesting(AppFlavor.staging);

      expect(AppEnvironment.isDevelopment, isFalse);
      expect(AppEnvironment.isStaging, isTrue);
      expect(AppEnvironment.isProduction, isFalse);
      expect(AppEnvironment.appName, 'Scan & Go (Staging)');
      expect(AppEnvironment.isMockEnabled, isTrue);
    });

    test('AppEnvironment strictly disables all mock features for Production flavor', () {
      AppEnvironment.resetForTesting(AppFlavor.prod);

      expect(AppEnvironment.isDevelopment, isFalse);
      expect(AppEnvironment.isStaging, isFalse);
      expect(AppEnvironment.isProduction, isTrue);
      expect(AppEnvironment.appName, 'Scan & Go');
      expect(AppEnvironment.isMockEnabled, isFalse);
      expect(AppEnvironment.allowMockAuth, isFalse);
      expect(AppEnvironment.showQuickTestChips, isFalse);
    });

    testWidgets('MockScannerHelper renders empty widget (SizedBox.shrink) in Production', (tester) async {
      AppEnvironment.resetForTesting(AppFlavor.prod);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LocalizationProvider()),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return MockScannerHelper(
                    localization: Provider.of<LocalizationProvider>(context, listen: false),
                    themeProvider: Provider.of<ThemeProvider>(context, listen: false),
                    onScanProduct: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      );

      // In production, no ActionChip or quick scan helper text should appear
      expect(find.byType(ActionChip), findsNothing);
      expect(find.byType(SizedBox), findsWidgets);
    });

    test('AuthProvider rejects direct balance addition and spendBalance in non-dev environment', () async {
      AppEnvironment.resetForTesting(AppFlavor.prod);
      final auth = AuthProvider();

      expect(auth.balance, 0.0);
      await auth.addBalance(100.0);
      // In prod, direct addBalance must be rejected and balance remain 0
      expect(auth.balance, 0.0);

      final spendOk = await auth.spendBalance(10.0);
      expect(spendOk, isFalse);
    });

    test('AuthProvider allows balance addition only in Development mode', () async {
      AppEnvironment.resetForTesting(AppFlavor.dev);
      final auth = AuthProvider();

      expect(auth.balance, 0.0);
      await auth.addBalance(50.0);
      expect(auth.balance, 50.0);
    });

    test('AppFlavor.fromString parses environment strings accurately', () {
      expect(AppFlavor.fromString('dev'), AppFlavor.dev);
      expect(AppFlavor.fromString('development'), AppFlavor.dev);
      expect(AppFlavor.fromString('staging'), AppFlavor.staging);
      expect(AppFlavor.fromString('prod'), AppFlavor.prod);
      expect(AppFlavor.fromString('production'), AppFlavor.prod);
      expect(AppFlavor.fromString('UNKNOWN'), AppFlavor.dev); // default fallback
    });
  });
}
