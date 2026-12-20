import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:scan_and_go/mock/mock_seed_products.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/providers/connectivity_provider.dart';
import 'package:scan_and_go/providers/localization_provider.dart';
import 'package:scan_and_go/providers/theme_provider.dart';
import 'package:scan_and_go/services/database_service.dart';
import 'package:scan_and_go/widgets/common/empty_states/empty_cart_view.dart';
import 'package:scan_and_go/widgets/common/empty_states/empty_search_view.dart';
import 'package:scan_and_go/widgets/offline_banner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget createTestWidget({required Widget child, CartProvider? cart, ConnectivityProvider? connectivity}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocalizationProvider>(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<CartProvider>(create: (_) => cart ?? CartProvider()),
        ChangeNotifierProvider<ConnectivityProvider>(create: (_) => connectivity ?? ConnectivityProvider()),
      ],
      child: MaterialApp(
        home: Scaffold(body: child),
      ),
    );
  }

  group('Illustrated Empty States Tests', () {
    setUp(() {
      // Katalog otomatik mock ürünlerle dolmadığı için öneri listesi testte
      // açıkça beslenir.
      DatabaseService.refreshProducts(mockSeedProducts);
    });

    tearDown(() {
      DatabaseService.refreshProducts(const []);
    });

    testWidgets('EmptyCartView renders vector illustration, texts and invokes onOpenScanner', (tester) async {
      bool scannerOpened = false;

      await tester.pumpWidget(
        createTestWidget(
          child: EmptyCartView(
            isShared: false,
            onOpenScanner: () {
              scannerOpened = true;
            },
          ),
        ),
      );

      // Verify custom vector art exists
      expect(find.byType(CustomPaint), findsWidgets);

      // Verify CTA button exists
      final scanBtn = find.widgetWithText(ElevatedButton, 'Barkod Okutmaya Başla');
      expect(scanBtn, findsOneWidget);

      // Tap CTA button
      await tester.tap(scanBtn);
      await tester.pump();

      expect(scannerOpened, isTrue);
    });

    testWidgets('EmptyCartView popular recommendations allow quick add to cart', (tester) async {
      final cart = CartProvider();

      await tester.pumpWidget(
        createTestWidget(
          cart: cart,
          child: const EmptyCartView(isShared: false),
        ),
      );

      // Recommendations header should be displayed
      expect(find.text('Önerilen Popüler Ürünler 🔥'), findsOneWidget);

      // Tap the first quick add (+) icon
      final addIcon = find.byIcon(Icons.add_rounded).first;
      expect(addIcon, findsWidgets);

      await tester.tap(addIcon);
      await tester.pump();

      // Cart should now have 1 item
      expect(cart.totalItems, greaterThan(0));
    });

    testWidgets('EmptySearchView renders illustration, query and invokes onCategorySelected', (tester) async {
      String? selectedCategory;

      await tester.pumpWidget(
        createTestWidget(
          child: EmptySearchView(
            searchQuery: 'bulunmayan_urun_123',
            onCategorySelected: (cat) {
              selectedCategory = cat;
            },
          ),
        ),
      );

      // Verify title & query
      expect(find.text('Sonuç Bulunamadı'), findsOneWidget);
      expect(find.textContaining('bulunmayan_urun_123'), findsOneWidget);

      // Verify smart category chips are rendered
      expect(find.text('Atıştırmalık'), findsOneWidget);
      expect(find.text('İçecekler'), findsOneWidget);

      // Tap Atıştırmalık chip
      await tester.tap(find.text('Atıştırmalık'));
      await tester.pumpAndSettle();

      expect(selectedCategory, equals('Atıştırmalık'));
    });

    testWidgets('OfflineBanner displays calm offline mode card with dialog and sync transition', (tester) async {
      final connectivity = ConnectivityProvider();
      connectivity.setOnline(false);

      await tester.pumpWidget(
        createTestWidget(
          connectivity: connectivity,
          child: const OfflineBanner(),
        ),
      );

      // Calm offline shopping card
      expect(find.byKey(const ValueKey('offline_card')), findsOneWidget);
      expect(find.text('Çevrimdışı Alışveriş Modu ⚡'), findsOneWidget);

      // Test "Nasıl Çalışır?" dialog
      final howItWorks = find.text('Nasıl Çalışır?');
      expect(howItWorks, findsOneWidget);

      await tester.tap(howItWorks);
      await tester.pumpAndSettle();

      expect(find.text('Çevrimdışı Alışveriş Nasıl Çalışır?'), findsOneWidget);

      // Close dialog
      await tester.tap(find.text('Kapat'));
      await tester.pumpAndSettle();

      // Reconnect online
      connectivity.setOnline(true);
      await tester.pump(const Duration(milliseconds: 500));

      // Should transition to online synced card
      expect(find.byKey(const ValueKey('online_synced_card')), findsOneWidget);
      expect(find.text('İnternet bağlantısı sağlandı. Stoklar senkronize edildi.'), findsOneWidget);

      // Advance clock past timer to allow auto-dismiss
      await tester.pump(const Duration(milliseconds: 4000));
    });
  });
}
