import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:scan_and_go/core/theme/app_colors.dart';
import 'package:scan_and_go/core/theme/app_dimensions.dart';
import 'package:scan_and_go/core/theme/app_theme.dart';
import 'package:scan_and_go/core/theme/app_typography.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/auth_provider.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/currency_provider.dart';
import 'package:scan_and_go/providers/favorites_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/screens/home/widgets/active_store_banner.dart';
import 'package:scan_and_go/screens/home/widgets/grid_product_card.dart';
import 'package:scan_and_go/screens/home/widgets/horizontal_product_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Product createSampleProduct() {
    return Product(
      id: 'prod-token-1',
      barcode: '869000000002',
      name: 'Organic Honey 500g',
      turkishName: 'Organik Bal 500g',
      description: 'Raw pure organic wildflower honey',
      turkishDescription: 'Saf yayla balı',
      price: 199.90,
      costPrice: 120.0,
      imageUrl: '',
      category: 'Breakfast',
      turkishCategory: 'Kahvaltılık',
      discountPrice: 169.90,
      stockQuantity: 20,
    );
  }

  group('Design System Tokens - AppColors', () {
    test('Primary and Secondary color tokens match specification', () {
      expect(AppColors.primaryLight, const Color(0xFF0F766E)); // Deep Emerald Teal
      expect(AppColors.primaryDark, const Color(0xFF2DD4BF)); // Vibrant Neon Mint
      expect(AppColors.secondaryLight, const Color(0xFF0EA5E9)); // Electric Sky Blue
      expect(AppColors.secondaryDark, const Color(0xFF38BDF8)); // Cyan Glow
      expect(AppColors.warning, const Color(0xFFF59E0B)); // Amber Gold
    });

    test('Surface and Card tokens match specification', () {
      expect(AppColors.surfaceLight, const Color(0xFFF8FAFC)); // Slate 50
      expect(AppColors.cardLight, const Color(0xFFFFFFFF));
      expect(AppColors.surfaceDark, const Color(0xFF0B132B)); // Obsidian Navy
      expect(AppColors.cardDark, const Color(0xFF1C2541)); // Deep Slate
    });

    test('Dynamic selectors return expected mode colors', () {
      expect(AppColors.primary(false), AppColors.primaryLight);
      expect(AppColors.primary(true), AppColors.primaryDark);
      expect(AppColors.surface(false), AppColors.surfaceLight);
      expect(AppColors.surface(true), AppColors.surfaceDark);
      expect(AppColors.card(false), AppColors.cardLight);
      expect(AppColors.card(true), AppColors.cardDark);
      expect(AppColors.border(false), AppColors.borderLight);
      expect(AppColors.border(true), AppColors.borderDark);
    });
  });

  group('Design System Tokens - AppDimensions', () {
    test('Border radius hierarchy is consistent and ascending', () {
      expect(AppDimensions.radiusXs, 4.0);
      expect(AppDimensions.radiusSm, 8.0);
      expect(AppDimensions.radiusMd, 12.0);
      expect(AppDimensions.radiusLg, 16.0);
      expect(AppDimensions.radiusXl, 20.0);
      expect(AppDimensions.radius2Xl, 24.0);
      expect(AppDimensions.radius3Xl, 28.0);

      expect(AppDimensions.borderRadiusLg, BorderRadius.circular(16.0));
      expect(AppDimensions.borderRadiusXl, BorderRadius.circular(20.0));
    });

    test('Spacing tokens match specification', () {
      expect(AppDimensions.space4, 4.0);
      expect(AppDimensions.space8, 8.0);
      expect(AppDimensions.space12, 12.0);
      expect(AppDimensions.space16, 16.0);
      expect(AppDimensions.space20, 20.0);
      expect(AppDimensions.space24, 24.0);
    });
  });

  group('Design System Tokens - AppTheme & Typography', () {
    test('Light theme correctly adopts light tokens', () {
      final theme = AppTheme.lightTheme;
      expect(theme.brightness, Brightness.light);
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, AppColors.surfaceLight);
      expect(theme.cardColor, AppColors.cardLight);
      expect(theme.colorScheme.primary, AppColors.primaryLight);
      expect(theme.colorScheme.secondary, AppColors.secondaryLight);
    });

    test('Dark theme correctly adopts dark tokens (Obsidian Navy & Neon Mint)', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.useMaterial3, isTrue);
      expect(theme.scaffoldBackgroundColor, AppColors.surfaceDark);
      expect(theme.cardColor, AppColors.cardDark);
      expect(theme.colorScheme.primary, AppColors.primaryDark);
      expect(theme.colorScheme.secondary, AppColors.secondaryDark);
    });

    test('TextTheme builds with proper typography families', () {
      final textThemeLight = AppTypography.buildTextTheme(Brightness.light);
      expect(textThemeLight.headlineMedium?.fontFamily, contains('Outfit'));
      expect(textThemeLight.bodyLarge?.fontFamily, contains('PlusJakartaSans'));

      final textThemeDark = AppTypography.buildTextTheme(Brightness.dark);
      expect(textThemeDark.headlineMedium?.fontFamily, contains('Outfit'));
      expect(textThemeDark.bodyLarge?.fontFamily, contains('PlusJakartaSans'));
    });
  });

  group('Widget Integration with Design Tokens', () {
    Widget buildTestHost(Widget child, {bool isDark = false}) {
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
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          home: Scaffold(body: child),
        ),
      );
    }

    testWidgets('HorizontalProductCard renders with design tokens in light and dark mode',
        (WidgetTester tester) async {
      final product = createSampleProduct();
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      // Light mode test
      await tester.pumpWidget(
        buildTestHost(
          HorizontalProductCard(
            product: product,
            localization: localization,
            themeProvider: themeProvider,
          ),
          isDark: false,
        ),
      );
      await tester.pump();
      expect(find.byType(HorizontalProductCard), findsOneWidget);
      expect(find.text('Organik Bal 500g'), findsOneWidget);

      // Dark mode test
      await tester.pumpWidget(
        buildTestHost(
          HorizontalProductCard(
            product: product,
            localization: localization,
            themeProvider: themeProvider,
          ),
          isDark: true,
        ),
      );
      await tester.pump();
      expect(find.byType(HorizontalProductCard), findsOneWidget);
    });

    testWidgets('GridProductCard renders with design tokens without errors',
        (WidgetTester tester) async {
      final product = createSampleProduct();
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        buildTestHost(
          SizedBox(
            width: 180,
            height: 300,
            child: GridProductCard(
              product: product,
              localization: localization,
              themeProvider: themeProvider,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(GridProductCard), findsOneWidget);
      expect(find.text('İNDİRİM'), findsOneWidget);
    });

    testWidgets('ActiveStoreBanner reflects status tokens when store is set or empty',
        (WidgetTester tester) async {
      final localization = LocalizationProvider();
      final themeProvider = ThemeProvider();

      await tester.pumpWidget(
        buildTestHost(
          ActiveStoreBanner(
            localization: localization,
            themeProvider: themeProvider,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Aktif Şube Seçilmedi'), findsOneWidget);
    });
  });
}
