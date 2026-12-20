import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scan_and_go/main.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUp(() async {
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    // Disable Google Fonts runtime fetching in tests to prevent asset loading exceptions
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Smoke test - App compiles and loads login screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LocalizationProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: const ScanAndGoApp(),
      ),
    );

    // Let the auto login futures complete and rebuild the app
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    // Verify that the login screen is loaded and shows login screen title 'Hoş Geldiniz' (default Turkish)
    expect(find.text('Hoş Geldiniz'), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
  });
}
