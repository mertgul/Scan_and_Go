import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scan_and_go/models/store.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/shared_cart_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/scanner_screen.dart';

void main() {
  group('Continuous / Batch Scanning Anti-Duplicate Tests', () {
    late CartProvider cart;
    late LocalizationProvider localization;
    late ThemeProvider theme;
    late SharedCartProvider sharedCart;
    late AuthProvider auth;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      // LocalizationProvider / AuthProvider açılışta SharedPreferences okur;
      // test ortamında platform eklentisi olmadığı için sahte değerler verilir.
      SharedPreferences.setMockInitialValues({});
      cart = CartProvider();
      cart.setActiveStore(
        Store(
          id: 'test_store',
          name: 'Test Store',
          address: 'Test Address',
          latitude: 41.0,
          longitude: 29.0,
          radiusInMeters: 100,
        ),
        isCatalogMode: false,
      );
      localization = LocalizationProvider();
      theme = ThemeProvider();
      sharedCart = SharedCartProvider();
      auth = AuthProvider();
    });

    testWidgets('ScannerScreen renders batch toggle and responds to mode switch', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: localization),
            ChangeNotifierProvider.value(value: theme),
            ChangeNotifierProvider.value(value: sharedCart),
            ChangeNotifierProvider.value(value: auth),
          ],
          child: const MaterialApp(
            home: ScannerScreen(),
          ),
        ),
      );

      await tester.pump();

      // Varsayılan tekli tarama modunu doğrula
      expect(find.byType(ScannerScreen), findsOneWidget);
      expect(find.text('TEKLİ TARAMA MODU'), findsOneWidget);

      // Seri tarama butonuna tıkla (Bolt ikonu)
      final boltButton = find.byIcon(Icons.bolt_outlined);
      expect(boltButton, findsOneWidget);
      await tester.tap(boltButton);
      await tester.pump();

      // Seri tarama modunun aktifleştiğini doğrula (AppBar ikonu + HUD rozeti)
      expect(find.byIcon(Icons.bolt), findsNWidgets(2));
      expect(find.textContaining('SERİ MOD'), findsOneWidget);
      // Hem HUD badge hem SnackBar içinde yer alır
      expect(find.textContaining('Mükerrer Korumalı'), findsNWidgets(2));
    });
  });
}
