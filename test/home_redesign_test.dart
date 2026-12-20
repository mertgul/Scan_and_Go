import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';

import 'package:scan_and_go/core/theme/app_theme.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/currency_provider.dart';
import 'package:scan_and_go/providers/favorites_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/providers/voice_assistant_provider.dart';
import 'package:scan_and_go/providers/connectivity_provider.dart';
import 'package:scan_and_go/screens/home_screen.dart';
import 'package:scan_and_go/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUp(() async {
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;

    DatabaseService.refreshProducts([
      Product(
        id: 'p1',
        barcode: '2700002000000',
        name: 'Bunch Tomato',
        turkishName: 'Domates Salkım',
        description: 'Fresh greenhouse tomato',
        turkishDescription: 'Taze salkım domates',
        price: 54.90,
        costPrice: 30.00,
        discountPrice: 39.90,
        imageUrl: '',
        category: 'Produce',
        turkishCategory: 'Meyve & Sebze',
        isWeighted: true,
        unit: 'kg',
        weightGrams: 1000,
      ),
      Product(
        id: 'p2',
        barcode: '8680131410214',
        name: 'Fresh Milk 1L',
        turkishName: 'Günlük Süt 1 L',
        description: 'Semi-skimmed milk',
        turkishDescription: 'Yarım Yağlı Süt',
        price: 39.90,
        costPrice: 24.00,
        discountPrice: 32.50,
        imageUrl: '',
        category: 'Dairy',
        turkishCategory: 'Süt & Kahvaltı',
      ),
    ]);
  });

  tearDown(() {
    DatabaseService.refreshProducts([]);
  });

  Widget buildHost({bool isDark = false}) {
    final themeProvider = ThemeProvider();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CurrencyProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => VoiceAssistantProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
        home: const HomeScreen(),
      ),
    );
  }

  testWidgets('Redesigned HomeScreen renders all visual sections and 5 bottom nav tabs cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildHost());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Bottom navigation tabs
    expect(find.text('Ana Sayfa'), findsOneWidget);
    expect(find.text('Kategoriler'), findsWidgets);
    expect(find.text('Sepetim'), findsOneWidget);
    expect(find.text('Favorilerim'), findsOneWidget);
    expect(find.text('Hesabım'), findsOneWidget);

    // Header, search bar, hero slider & categories
    expect(find.text('Scan&Go'), findsOneWidget);
    expect(find.text('Şube Seçin'), findsOneWidget);
    expect(find.text('Ürün, kategori veya marka ara'), findsOneWidget);
    expect(find.text('Taptaze ürünler,\ntaptaze fırsatlar.'), findsOneWidget);
    expect(find.text('Meyve & Sebze'), findsOneWidget);
    expect(find.text('Atıştırmalık'), findsOneWidget);

    // Scroll down to check deals and Money banner
    await tester.scrollUntilVisible(
      find.text('Kaçırılmayacak fırsatlar'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(find.text('Kaçırılmayacak fırsatlar'), findsOneWidget);
    expect(find.text('Domates Salkım'), findsWidgets);
    expect(find.text('%27'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Money ile daha avantajlı'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(find.text('Money ile daha avantajlı'), findsOneWidget);

    // Switch to Categories tab
    await tester.tap(find.text('Kategoriler').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kategorilerde ürün ara...'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
