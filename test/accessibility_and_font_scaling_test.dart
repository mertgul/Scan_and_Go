import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scan_and_go/main.dart';
import 'package:scan_and_go/models/cart_item.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/currency_provider.dart';
import 'package:scan_and_go/providers/favorites_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/cart/widgets/cart_item_tile.dart';
import 'package:scan_and_go/screens/cart/widgets/cart_summary.dart';
import 'package:scan_and_go/screens/home/widgets/grid_product_card.dart';
import 'package:scan_and_go/screens/home/widgets/horizontal_product_card.dart';
import 'package:scan_and_go/screens/scanner/widgets/laser_scanner_line.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  setUp(() async {
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Product makeSampleProduct({
    String id = 'prod-1',
    String name = 'Organic Extra Virgin Olive Oil 1L Special Edition',
    String turkishName = 'Organik Sızma Zeytinyağı 1L Özel Seri',
    double price = 149.99,
    double? discountPrice = 119.99,
  }) {
    return Product(
      id: id,
      barcode: '869000000001',
      name: name,
      turkishName: turkishName,
      description: 'Long description about organic cold pressed olive oil',
      turkishDescription: 'Soğuk sıkım organik zeytinyağı açıklaması',
      price: price,
      costPrice: 80.0,
      imageUrl: '', // Empty imageUrl renders fallback icon cleanly without infinite progress indicator
      category: 'Oil',
      turkishCategory: 'Sıvı Yağ',
      discountPrice: discountPrice,
      stockQuantity: 15,
      aisleX: 2,
      aisleY: 4,
    );
  }

  Widget wrapWithScaffold(Widget child, {TextScaler? textScaler}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CurrencyProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
      ],
      child: MaterialApp(
        builder: (context, materialChild) {
          if (textScaler != null) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(textScaler: textScaler),
              child: materialChild!,
            );
          }
          return materialChild!;
        },
        home: Scaffold(
          body: child,
        ),
      ),
    );
  }

  group('Accessibility & Dynamic Typography (A11y)', () {
    testWidgets('MaterialApp.builder clamps extreme text scalers within 0.85x and 1.6x',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => LocalizationProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => CurrencyProvider()),
          ],
          child: Builder(
            builder: (context) {
              return MediaQuery(
                // Simulate OS scale factor of 2.5x (extremely large accessibility font)
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2.5)),
                child: const ScanAndGoApp(),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final BuildContext innerContext = tester.element(find.byType(Scaffold).first);
      final observedScale = MediaQuery.textScalerOf(innerContext).scale(1.0);

      // Clamped to maximum 1.6
      expect(observedScale, lessThanOrEqualTo(1.61));
      expect(observedScale, greaterThanOrEqualTo(1.59));
    });

    testWidgets('LaserScannerLine is wrapped in ExcludeSemantics to prevent screen reader spam',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LaserScannerLine(
                  laserAnimation: AlwaysStoppedAnimation<double>(0.5),
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(LaserScannerLine),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });

    testWidgets('CartItemTile renders cleanly without overflow under 1.5x font scaling',
        (WidgetTester tester) async {
      final product = makeSampleProduct();
      final item = CartItem(product: product, quantity: 3);
      final cartProvider = CartProvider();
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        wrapWithScaffold(
          SizedBox(
            width: 360,
            child: CartItemTile(
              item: item,
              cart: cartProvider,
              localization: localization,
              themeProvider: themeProvider,
            ),
          ),
          textScaler: const TextScaler.linear(1.5),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // No RenderFlex overflow
      expect(tester.takeException(), isNull);

      // Verify semantics
      expect(find.bySemanticsLabel(RegExp('adet', caseSensitive: false)), findsWidgets);
    });

    testWidgets('CartSummary renders cleanly without overflow under 1.5x font scaling',
        (WidgetTester tester) async {
      final cartProvider = CartProvider();
      final product = makeSampleProduct();
      cartProvider.addItem(product);
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        wrapWithScaffold(
          SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: CartSummary(
                cart: cartProvider,
                themeProvider: themeProvider,
                localization: localization,
                onCheckout: () {},
              ),
            ),
          ),
          textScaler: const TextScaler.linear(1.5),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel(RegExp('Toplam Tutar|Total Amount', caseSensitive: false)), findsWidgets);
    });

    testWidgets('HorizontalProductCard renders without overflow and has button semantics under 1.5x font scaling',
        (WidgetTester tester) async {
      final product = makeSampleProduct();
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        wrapWithScaffold(
          SizedBox(
            width: 360,
            child: HorizontalProductCard(
              product: product,
              themeProvider: themeProvider,
              localization: localization,
            ),
          ),
          textScaler: const TextScaler.linear(1.5),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel(RegExp('Sepete Ekle|Add to Cart', caseSensitive: false)), findsOneWidget);
    });

    testWidgets('GridProductCard renders without overflow under 1.5x font scaling in narrow column',
        (WidgetTester tester) async {
      final product = makeSampleProduct();
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        wrapWithScaffold(
          SizedBox(
            width: 175,
            height: 320,
            child: GridProductCard(
              product: product,
              themeProvider: themeProvider,
              localization: localization,
            ),
          ),
          textScaler: const TextScaler.linear(1.5),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel(RegExp('Sepete Ekle|Add to Cart', caseSensitive: false)), findsOneWidget);
    });
  });
}
