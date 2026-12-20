import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/mock/mock_seed_products.dart';
import 'package:scan_and_go/providers/cart_provider.dart';
import 'package:scan_and_go/services/database_service.dart';
import 'package:scan_and_go/services/voice_command_processor.dart';

void main() {
  group('VoiceCommandProcessor Tests', () {
    late CartProvider cart;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // Katalog artık otomatik mock ürünlerle dolmadığı için test verisi
      // açıkça yüklenir; böylece testler gerçek çalışma zamanına bağımlı olmaz.
      DatabaseService.refreshProducts(mockSeedProducts);
      cart = CartProvider();
      // Gerçek market alışveriş modu (katalog gezinti modu kapalı)
      cart.setActiveStore(null, isCatalogMode: false);
    });

    tearDown(() {
      DatabaseService.refreshProducts(const []);
    });

    test('Turkish morphology stemmer handles accusative, plural and consonant mutation', () {
      expect(VoiceCommandProcessor.stemTurkishWord('ekmeği'), 'ekmek');
      expect(VoiceCommandProcessor.stemTurkishWord('sütü'), 'süt');
      expect(VoiceCommandProcessor.stemTurkishWord('ayranı'), 'ayran');
      expect(VoiceCommandProcessor.stemTurkishWord('gofretler'), 'gofret');
      expect(VoiceCommandProcessor.stemTurkishWord('koladan'), 'kola');
      expect(VoiceCommandProcessor.stemTurkishWord('çikolatayı'), 'çikolata');
    });

    test('Greeting and Help intents are recognized naturally', () async {
      final greeting = await VoiceCommandProcessor.processCommand(
        'merhaba',
        cart: cart,
        isTurkish: true,
      );
      expect(greeting.actionType, VoiceActionType.greeting);
      expect(greeting.success, isTrue);

      final help = await VoiceCommandProcessor.processCommand(
        'ne yapabilirsin',
        cart: cart,
        isTurkish: true,
      );
      expect(help.actionType, VoiceActionType.help);
      expect(help.speechFeedback.contains('Örneğin'), isTrue);
    });

    test('Single product addition with Turkish number word', () async {
      expect(cart.totalItems, 0);

      final result = await VoiceCommandProcessor.processCommand(
        'sepete iki ayran ekle',
        cart: cart,
        isTurkish: true,
      );

      expect(result.actionType, VoiceActionType.addItems);
      expect(result.success, isTrue);
      expect(result.items.length, 1);
      expect(result.items.first.quantity, 2);
      expect(result.items.first.product.turkishName.toLowerCase().contains('ayran'), isTrue);
      expect(cart.totalItems, 2);
    });

    test('Compound multi-item addition with conjunction (ve / and)', () async {
      cart.clearCart();
      expect(cart.totalItems, 0);

      final result = await VoiceCommandProcessor.processCommand(
        'iki gofret ve bir ayran ekle',
        cart: cart,
        isTurkish: true,
      );

      expect(result.actionType, VoiceActionType.addItems);
      expect(result.success, isTrue);
      expect(result.items.length, 2);
      expect(cart.totalItems, 3);
      expect(result.speechFeedback.contains('Ülker Çikolatalı Gofret'), isTrue);
      expect(result.speechFeedback.contains('Sütaş Ayran'), isTrue);
    });

    test('Specific product price query returns exact price and discount if active', () async {
      final result = await VoiceCommandProcessor.processCommand(
        'eti karam gurme kaç para?',
        cart: cart,
        isTurkish: true,
      );

      expect(result.actionType, VoiceActionType.productPriceQuery);
      expect(result.success, isTrue);
      expect(result.speechFeedback.contains('TL'), isTrue);
      expect(result.speechFeedback.contains('Eti Karam Gurme'), isTrue);
    });

    test('Cart summary and clear cart commands operate accurately', () async {
      cart.clearCart();

      // Boş sepet özeti
      final emptySummary = await VoiceCommandProcessor.processCommand(
        'sepetimi oku',
        cart: cart,
        isTurkish: true,
      );
      expect(emptySummary.speechFeedback.contains('boş'), isTrue);

      // Ürün ekle
      await VoiceCommandProcessor.processCommand('1 gofret koy', cart: cart, isTurkish: true);
      expect(cart.totalItems, 1);

      // Dolu sepet özeti
      final filledSummary = await VoiceCommandProcessor.processCommand(
        'sepetimde ne var?',
        cart: cart,
        isTurkish: true,
      );
      expect(filledSummary.speechFeedback.contains('1 adet'), isTrue);

      // Sepeti temizleme
      final clearResult = await VoiceCommandProcessor.processCommand(
        'sepeti boşalt',
        cart: cart,
        isTurkish: true,
      );
      expect(clearResult.actionType, VoiceActionType.clearCart);
      expect(cart.totalItems, 0);
    });

    test('Remove item removes existing item from cart', () async {
      cart.clearCart();
      await VoiceCommandProcessor.processCommand('2 ayran ekle', cart: cart, isTurkish: true);
      expect(cart.totalItems, 2);

      final removeResult = await VoiceCommandProcessor.processCommand(
        'ayranı sepetten çıkar',
        cart: cart,
        isTurkish: true,
      );

      expect(removeResult.actionType, VoiceActionType.removeItems);
      expect(removeResult.success, isTrue);
      expect(cart.totalItems, 0);
    });

    test('Recommendations query highlights on-sale or best-value products', () async {
      final result = await VoiceCommandProcessor.processCommand(
        'indirimde ne var?',
        cart: cart,
        isTurkish: true,
      );

      expect(result.actionType, VoiceActionType.recommendation);
      expect(result.speechFeedback.contains('indirimde') || result.speechFeedback.contains('fiyatlı'), isTrue);
    });
  });
}
