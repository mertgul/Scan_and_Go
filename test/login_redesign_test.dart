import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/login/widgets/market_hero_illustration.dart';
import 'package:scan_and_go/screens/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUp(() async {
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildLoginApp({Size? size, double textScale = 1.0}) {
    final app = MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: MaterialApp(
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: const LoginScreen(),
      ),
    );
    if (size == null) return app;
    return SizedBox(width: size.width, height: size.height, child: app);
  }

  testWidgets('Market-themed LoginScreen renders animated illustration and transitions between login and sign-up',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildLoginApp());
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(MarketHeroIllustration), findsOneWidget);
    expect(find.text('Hoş Geldiniz'), findsOneWidget);
    expect(find.text('Giriş Yap'), findsOneWidget);
    expect(find.text('Oturumu açık tut'), findsOneWidget);
    expect(find.text('Şifremi Unuttum?'), findsOneWidget);
    expect(find.text('Google ile Devam Et'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Kayıt Olun'));
    await tester.tap(find.textContaining('Kayıt Olun'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Hesap Oluştur'), findsOneWidget);
    expect(find.text('Kayıt Ol'), findsOneWidget);
    expect(find.text('Ad Soyad'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Redesigned LoginScreen renders without overflow on 320px width at 1.6x text scale',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildLoginApp(textScale: 1.6));
    await tester.pump(const Duration(milliseconds: 1300));

    expect(find.byType(MarketHeroIllustration), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
