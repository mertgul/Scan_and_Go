import 'dart:math';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'database_service.dart';
import '../utils/string_similarity.dart';

/// Sesli komut sonucunun işlem türü
enum VoiceActionType {
  addItems,
  removeItems,
  clearCart,
  cartSummary,
  totalPrice,
  productPriceQuery,
  recommendation,
  categoryQuery,
  greeting,
  help,
  unknown,
}

/// Eyleme konu olan ürün ve miktarı
class VoiceActionItem {
  final Product product;
  final int quantity;
  final String? note;

  const VoiceActionItem({
    required this.product,
    required this.quantity,
    this.note,
  });
}

/// Zengin sesli asistan yanıt modeli
class VoiceCommandResult {
  final VoiceActionType actionType;
  final String speechFeedback;
  final List<VoiceActionItem> items;
  final bool success;

  const VoiceCommandResult({
    required this.actionType,
    required this.speechFeedback,
    this.items = const [],
    this.success = true,
  });

  bool get hasItems => items.isNotEmpty;

  @override
  String toString() => speechFeedback;
}

/// Akıllı, API anahtarı gerektirmeyen, doğal dil morfolojisi ve çoklu komut
/// desteğine sahip On-Device Sesli Komut ve NLU (Doğal Dil Anlama) İşlemcisi.
class VoiceCommandProcessor {
  // --- Sayı Kelimeleri Sözlükleri ---
  static const Map<String, int> _trNumbers = {
    'sıfır': 0, 'bir': 1, 'tek': 1, 'iki': 2, 'çift': 2, 'üç': 3, 'dört': 4,
    'beş': 5, 'altı': 6, 'yedi': 7, 'sekiz': 8, 'dokuz': 9, 'on': 10,
    'on bir': 11, 'on iki': 12, 'on üç': 13, 'on dört': 14, 'on beş': 15,
    'yirmi': 20, 'otuz': 30, 'kırk': 40, 'elli': 50, 'yüz': 100,
  };

  static const Map<String, int> _enNumbers = {
    'zero': 0, 'one': 1, 'single': 1, 'two': 2, 'couple': 2, 'three': 3,
    'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9,
    'ten': 10, 'eleven': 11, 'twelve': 12, 'twenty': 20,
  };

  // --- Yardımcı / Dolgu Kelimeleri ---
  static const _trUnits = ['tane', 'adet', 'paket', 'kutu', 'şişe', 'kilo', 'kg', 'porsiyon'];
  static const _enUnits = ['item', 'items', 'piece', 'pieces', 'unit', 'units', 'pack', 'packs', 'box', 'boxes', 'bottle', 'bottles'];

  /// Ana komut işleme giriş noktası
  static Future<VoiceCommandResult> processCommand(String command, {
    required CartProvider cart,
    required bool isTurkish,
  }) async {
    final rawCmd = command.trim();
    if (rawCmd.isEmpty) {
      return VoiceCommandResult(
        actionType: VoiceActionType.unknown,
        speechFeedback: isTurkish
            ? 'Sizi duyamadım, lütfen tekrar deneyin.'
            : 'I could not hear you, please try again.',
        success: false,
      );
    }

    final lower = rawCmd.toLowerCase();

    // 1. Selamlama ve Yardım Komutları
    if (_isGreeting(lower, isTurkish)) {
      return VoiceCommandResult(
        actionType: VoiceActionType.greeting,
        speechFeedback: isTurkish
            ? 'Merhaba! Size nasıl yardımcı olabilirim? Sepetinize ürün ekleyebilir, fiyat sorabilir veya sepetinizi okumamı isteyebilirsiniz.'
            : 'Hello! How can I help you? You can add items to your cart, check prices, or ask me to read your cart.',
      );
    }

    if (_isHelp(lower, isTurkish)) {
      return VoiceCommandResult(
        actionType: VoiceActionType.help,
        speechFeedback: isTurkish
            ? 'Örneğin: "sepete iki ayran ekle", "sütü sepetten çıkar", "gofret kaç para?", "indirimde ne var?" veya "sepetimi oku" diyebilirsiniz.'
            : 'For example: "add two ayran to cart", "remove milk", "how much is wafer?", "any discounts?" or "read my cart".',
      );
    }

    // 2. Sepeti Tamamen Boşaltma / Temizleme
    if (_isClearCart(lower, isTurkish)) {
      cart.clearCart();
      return VoiceCommandResult(
        actionType: VoiceActionType.clearCart,
        speechFeedback: isTurkish
            ? 'Sepetiniz tamamen boşaltıldı.'
            : 'Your cart has been completely cleared.',
      );
    }

    // 3. İndirimler ve Tavsiye / Öneri
    if (_isRecommendation(lower, isTurkish)) {
      return _handleRecommendation(isTurkish: isTurkish);
    }

    // 4. Sepet Durumu / İçeriğini Okuma
    if (_isCartSummary(lower, isTurkish)) {
      return _handleCartSummary(cart, isTurkish: isTurkish);
    }

    // 5. Belirli Bir Ürünün Fiyatını Sorma
    if (_isPriceQuery(lower, isTurkish)) {
      final priceResult = _handlePriceQuery(lower, isTurkish: isTurkish);
      if (priceResult != null) return priceResult;
    }

    // 6. Toplam Tutar / Ödeme Tutarı Sorma
    if (_isTotalPrice(lower, isTurkish)) {
      return VoiceCommandResult(
        actionType: VoiceActionType.totalPrice,
        speechFeedback: isTurkish
            ? 'Sepetinizin toplam tutarı ${cart.total.toStringAsFixed(2)} Türk Lirası.'
            : 'Your total cart amount is ${cart.total.toStringAsFixed(2)} dollars.',
      );
    }

    // 7. Kategori / Reyon Sorma
    if (_isCategoryQuery(lower, isTurkish)) {
      return _handleCategoryQuery(isTurkish: isTurkish);
    }

    // 8. Sepetten Ürün Çıkarma (Remove)
    if (_isRemoveCommand(lower, isTurkish)) {
      return _handleRemoveItems(lower, cart: cart, isTurkish: isTurkish);
    }

    // 9. Sepete Ürün Ekleme (Add) - Çoklu ürün ve adet desteği
    if (_isAddCommand(lower, isTurkish)) {
      return _handleAddItems(lower, cart: cart, isTurkish: isTurkish);
    }

    // 10. Son Şans Doğrudan Ürün Arama Ekleme (Kullanıcı sadece "2 ayran" veya "süt" demişse)
    final directAddAttempt = _handleAddItems(lower, cart: cart, isTurkish: isTurkish, isDirectAttempt: true);
    if (directAddAttempt.success) {
      return directAddAttempt;
    }

    // 11. Anlaşılamayan Komut
    return VoiceCommandResult(
      actionType: VoiceActionType.unknown,
      speechFeedback: isTurkish
          ? 'Komut anlaşılamadı. Ürün eklemek için "iki ayran ekle", fiyat öğrenmek için "gofret kaç para?" veya "sepetimi oku" diyebilirsiniz.'
          : 'Command not recognized. Try saying "add two waters", "how much is wafer?" or "read my cart".',
      success: false,
    );
  }

  // ==========================================
  // NİYET (INTENT) TESPİT YARDIMCILARI
  // ==========================================

  static bool _isGreeting(String cmd, bool isTurkish) {
    if (isTurkish) {
      return RegExp(r'\b(merhaba|selam|selamlar|günaydın|iyi günler|hey|tünaydın)\b').hasMatch(cmd);
    }
    return RegExp(r'\b(hello|hi|hey|good morning|good afternoon)\b').hasMatch(cmd);
  }

  static bool _isHelp(String cmd, bool isTurkish) {
    if (isTurkish) {
      return RegExp(r'\b(yardım|ne yapabilirsin|neler yapabilirsin|komutlar|nasıl kullanılır|özellikler)\b').hasMatch(cmd);
    }
    return RegExp(r'\b(help|what can you do|commands|how to use|features)\b').hasMatch(cmd);
  }

  static bool _isClearCart(String cmd, bool isTurkish) {
    if (isTurkish) {
      return (cmd.contains('sepeti') && (cmd.contains('boşalt') || cmd.contains('temizle') || cmd.contains('sıfırla'))) ||
          cmd.contains('tümünü sil') || cmd.contains('hepsini sil') || cmd.contains('hepsini kaldır');
    }
    return (cmd.contains('cart') && (cmd.contains('clear') || cmd.contains('empty') || cmd.contains('reset'))) ||
        cmd.contains('delete all') || cmd.contains('remove all');
  }

  static bool _isCartSummary(String cmd, bool isTurkish) {
    if (isTurkish) {
      if (cmd.contains('indirim') || cmd.contains('kampanya')) return false;
      return (cmd.contains('sepet') && (cmd.contains('ne var') || cmd.contains('neler var'))) ||
          cmd.contains('sepeti oku') || cmd.contains('sepetimi oku') ||
          cmd.contains('sepeti listele') || cmd.contains('neler aldım') || cmd.contains('sepet durumu') ||
          cmd.contains('sepetimde ne') || cmd.contains('ürünlerimi oku') || cmd == 'ne var';
    }
    if (cmd.contains('discount') || cmd.contains('sale')) return false;
    return cmd.contains('what is in') || cmd.contains('read cart') || cmd.contains('read my cart') ||
        cmd.contains('list my items') || cmd.contains('cart summary') || cmd.contains('show my cart');
  }

  static bool _isTotalPrice(String cmd, bool isTurkish) {
    if (isTurkish) {
      return (cmd.contains('toplam') && (cmd.contains('tutar') || cmd.contains('fiyat') || cmd.contains('kaç') || cmd.contains('ne kadar'))) ||
          cmd.contains('kaç para tuttu') || cmd.contains('borcum ne') || cmd.contains('kaç tl tuttu') ||
          cmd.contains('hesap ne kadar') || (cmd.contains('ödeme') && !cmd.contains('kart'));
    }
    return cmd.contains('total amount') || cmd.contains('cart total') || cmd.contains('how much is total') ||
        cmd.contains('how much to pay') || cmd.contains('checkout amount');
  }

  static bool _isPriceQuery(String cmd, bool isTurkish) {
    if (isTurkish) {
      return cmd.contains('fiyatı ne') || cmd.contains('fiyatı nedir') || cmd.contains('kaç para') ||
          cmd.contains('kaç tl') || cmd.contains('kaça') || cmd.contains('ne kadar') || cmd.contains('fiyatı kaç');
    }
    return cmd.contains('how much is') || cmd.contains('price of') || cmd.contains('cost of') || cmd.contains('what is the price');
  }

  static bool _isRecommendation(String cmd, bool isTurkish) {
    if (isTurkish) {
      return cmd.contains('indirimde ne') || cmd.contains('indirimli ürün') || cmd.contains('kampanya') ||
          cmd.contains('fırsat') || cmd.contains('ne önerirsin') || cmd.contains('en ucuz') || cmd.contains('tavsiye');
    }
    return cmd.contains('discount') || cmd.contains('on sale') || cmd.contains('deal') ||
        cmd.contains('recommend') || cmd.contains('cheapest');
  }

  static bool _isCategoryQuery(String cmd, bool isTurkish) {
    if (isTurkish) {
      return cmd.contains('reyon') || cmd.contains('kategori') || cmd.contains('hangi ürünler') ||
          cmd.contains('içecekler') || cmd.contains('atıştırmalık');
    }
    return cmd.contains('aisle') || cmd.contains('category') || cmd.contains('categories') ||
        cmd.contains('beverages') || cmd.contains('snacks');
  }

  static bool _isRemoveCommand(String cmd, bool isTurkish) {
    if (isTurkish) {
      return cmd.contains('çıkar') || cmd.contains('sil') || cmd.contains('kaldır') ||
          cmd.contains('eksilt') || cmd.contains('vazgeçtim') || cmd.contains('iptal et');
    }
    return cmd.contains('remove') || cmd.contains('delete') || cmd.contains('drop') ||
        cmd.contains('discard') || cmd.contains('take out');
  }

  static bool _isAddCommand(String cmd, bool isTurkish) {
    if (isTurkish) {
      return cmd.contains('ekle') || cmd.contains('koy') || cmd.contains('at') ||
          cmd.contains('ilave et') || cmd.contains('al') || cmd.contains('almak istiyorum') ||
          cmd.contains('lazım') || cmd.contains('sepetle') || cmd.contains('sepete');
    }
    return cmd.contains('add') || cmd.contains('put') || cmd.contains('insert') ||
        cmd.contains('buy') || cmd.contains('take') || cmd.contains('want');
  }

  // ==========================================
  // EYLEM İŞLEYİCİLERİ (ACTION HANDLERS)
  // ==========================================

  static VoiceCommandResult _handleCartSummary(CartProvider cart, {required bool isTurkish}) {
    if (cart.items.isEmpty) {
      return VoiceCommandResult(
        actionType: VoiceActionType.cartSummary,
        speechFeedback: isTurkish ? 'Sepetiniz şu anda boş.' : 'Your cart is currently empty.',
      );
    }

    final buffer = StringBuffer();
    if (isTurkish) {
      buffer.write('Sepetinizde ${cart.totalItems} parça ürün var: ');
      final itemDescriptions = cart.items.map((i) => '${i.quantity} adet ${i.product.turkishName}').toList();
      buffer.write(itemDescriptions.join(', '));
      buffer.write('. Toplam tutar: ${cart.total.toStringAsFixed(2)} Türk Lirası.');
    } else {
      buffer.write('You have ${cart.totalItems} items in your cart: ');
      final itemDescriptions = cart.items.map((i) => '${i.quantity} ${i.product.name}').toList();
      buffer.write(itemDescriptions.join(', '));
      buffer.write('. Total is ${cart.total.toStringAsFixed(2)} dollars.');
    }

    return VoiceCommandResult(
      actionType: VoiceActionType.cartSummary,
      speechFeedback: buffer.toString(),
    );
  }

  static VoiceCommandResult _handleRecommendation({required bool isTurkish}) {
    final discounted = DatabaseService.products.where((p) => p.discountPrice != null).toList();
    if (discounted.isNotEmpty) {
      final item = discounted.first;
      final itemName = isTurkish ? item.turkishName : item.name;
      final origPrice = item.price.toStringAsFixed(2);
      final discPrice = item.discountPrice!.toStringAsFixed(2);

      return VoiceCommandResult(
        actionType: VoiceActionType.recommendation,
        speechFeedback: isTurkish
            ? 'Şu anda $itemName indirimde! $origPrice TL yerine sadece $discPrice TL. Sepete eklemek ister misiniz?'
            : '$itemName is on sale now! Was $origPrice, now only $discPrice. Would you like to add it?',
      );
    }

    final cheapest = List<Product>.from(DatabaseService.products)
      ..sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
    final item = cheapest.isNotEmpty ? cheapest.first : null;
    if (item != null) {
      final itemName = isTurkish ? item.turkishName : item.name;
      return VoiceCommandResult(
        actionType: VoiceActionType.recommendation,
        speechFeedback: isTurkish
            ? 'En uygun fiyatlı ürünümüz $itemName, yalnızca ${item.effectivePrice.toStringAsFixed(2)} TL.'
            : 'Our best priced item is $itemName at only ${item.effectivePrice.toStringAsFixed(2)} dollars.',
      );
    }

    return VoiceCommandResult(
      actionType: VoiceActionType.recommendation,
      speechFeedback: isTurkish
          ? 'Reyonlarımızdaki tüm ürünleri taze ve güncel olarak inceleyebilirsiniz.'
          : 'You can browse all fresh products in our aisles.',
    );
  }

  static VoiceCommandResult? _handlePriceQuery(String cmd, {required bool isTurkish}) {
    // Fiyat sorgulama anahtar kelimelerini temizle
    String query = cmd;
    final stopWords = isTurkish
        ? ['fiyatı ne', 'fiyatı nedir', 'kaç para', 'kaç tl', 'kaça', 'ne kadar', 'fiyatı kaç', 'fiyatı', 'fiyat', 'lütfen', 'nedir', 'acaba']
        : ['how much is', 'what is the price of', 'price of', 'cost of', 'price', 'cost', 'please'];

    for (var sw in stopWords) {
      query = query.replaceAll(sw, '');
    }
    query = query.trim();

    final product = _findProductByName(query, isTurkish: isTurkish);
    if (product != null) {
      final pName = isTurkish ? product.turkishName : product.name;
      if (product.discountPrice != null) {
        return VoiceCommandResult(
          actionType: VoiceActionType.productPriceQuery,
          speechFeedback: isTurkish
              ? '$pName şu anda indirimde! ${product.price.toStringAsFixed(2)} TL yerine sadece ${product.discountPrice!.toStringAsFixed(2)} TL.'
              : '$pName is currently on sale! Only ${product.discountPrice!.toStringAsFixed(2)} dollars instead of ${product.price.toStringAsFixed(2)}.',
        );
      } else {
        return VoiceCommandResult(
          actionType: VoiceActionType.productPriceQuery,
          speechFeedback: isTurkish
              ? '$pName fiyatı ${product.price.toStringAsFixed(2)} Türk Lirası.'
              : '$pName costs ${product.price.toStringAsFixed(2)} dollars.',
        );
      }
    }
    return null;
  }

  static VoiceCommandResult _handleCategoryQuery({required bool isTurkish}) {
    final categories = isTurkish
        ? 'Atıştırmalık, İçecekler, Süt & Kahvaltılık ve Temel Gıda'
        : 'Snacks, Beverages, Dairy & Breakfast, and Pantry';

    return VoiceCommandResult(
      actionType: VoiceActionType.categoryQuery,
      speechFeedback: isTurkish
          ? 'Mağazamızda $categories reyonları bulunmaktadır. Aradığınız ürünü sorabilirsiniz.'
          : 'We have $categories in our store. You can ask for any item you are looking for.',
    );
  }

  static VoiceCommandResult _handleRemoveItems(String cmd, {
    required CartProvider cart,
    required bool isTurkish,
  }) {
    String query = cmd;
    final stopWords = isTurkish
        ? ['çıkar', 'sil', 'kaldır', 'eksilt', 'sepetten', 'sepetimden', 'lütfen', 'vazgeçtim', 'iptal et', 'istiyorum']
        : ['remove', 'delete', 'take out', 'drop', 'from cart', 'from my cart', 'please', 'cancel'];

    for (var sw in stopWords) {
      query = query.replaceAll(sw, '');
    }
    query = query.trim();

    // Önce sepetteki ürünler arasından ara
    Product? targetProduct;
    for (var item in cart.items) {
      final match = _matchProduct(query, item.product, isTurkish: isTurkish);
      if (match) {
        targetProduct = item.product;
        break;
      }
    }

    // Sepette bulunamadıysa katalogda ara
    targetProduct ??= _findProductByName(query, isTurkish: isTurkish);

    if (targetProduct != null) {
      final storeProd = cart.getStoreProduct(targetProduct);
      final inCart = cart.items.any((i) => i.product.id == targetProduct!.id);
      if (inCart) {
        cart.removeItem(targetProduct);
        final name = isTurkish ? storeProd.turkishName : storeProd.name;
        return VoiceCommandResult(
          actionType: VoiceActionType.removeItems,
          items: [VoiceActionItem(product: storeProd, quantity: 1)],
          speechFeedback: isTurkish
              ? '$name sepetinizden çıkarıldı.'
              : 'Removed $name from your cart.',
        );
      } else {
        final name = isTurkish ? storeProd.turkishName : storeProd.name;
        return VoiceCommandResult(
          actionType: VoiceActionType.removeItems,
          speechFeedback: isTurkish
              ? '$name zaten sepetinizde bulunmuyor.'
              : '$name is not currently in your cart.',
          success: false,
        );
      }
    }

    return VoiceCommandResult(
      actionType: VoiceActionType.removeItems,
      speechFeedback: isTurkish
          ? 'Hangi ürünü sepetten çıkarmak istediğinizi anlayamadım.'
          : 'Could not understand which product you wanted to remove.',
      success: false,
    );
  }

  static VoiceCommandResult _handleAddItems(String cmd, {
    required CartProvider cart,
    required bool isTurkish,
    bool isDirectAttempt = false,
  }) {
    // 1. Cümleyi bağlaçlarla parçala (örn: "2 gofret ve 1 ayran ekle")
    final segments = _splitCompoundSegments(cmd, isTurkish: isTurkish);
    final addedActionItems = <VoiceActionItem>[];
    final failedItems = <String>[];

    for (var segment in segments) {
      final parsed = _extractQuantityAndProductQuery(segment, isTurkish: isTurkish);
      if (parsed.query.isEmpty) continue;

      final product = _findProductByName(parsed.query, isTurkish: isTurkish);
      if (product != null) {
        if (cart.isProductInStore(product)) {
          final added = cart.addProductWithQuantity(product, parsed.quantity);
          if (added) {
            final storeProd = cart.getStoreProduct(product);
            addedActionItems.add(VoiceActionItem(product: storeProd, quantity: parsed.quantity));
          } else {
            failedItems.add('${product.turkishName} (yetersiz stok)');
          }
        } else {
          failedItems.add('${product.turkishName} (şubede yok)');
        }
      } else {
        if (!isDirectAttempt) {
          failedItems.add(parsed.query);
        }
      }
    }

    if (addedActionItems.isNotEmpty) {
      final feedbackList = addedActionItems.map((ai) {
        final name = isTurkish ? ai.product.turkishName : ai.product.name;
        return '${ai.quantity} adet $name';
      }).toList();

      final feedbackString = feedbackList.join(' ve ');
      return VoiceCommandResult(
        actionType: VoiceActionType.addItems,
        items: addedActionItems,
        speechFeedback: isTurkish
            ? '$feedbackString sepetinize eklendi.'
            : 'Added ${feedbackList.join(' and ')} to your cart.',
        success: true,
      );
    }

    if (failedItems.isNotEmpty && !isDirectAttempt) {
      return VoiceCommandResult(
        actionType: VoiceActionType.addItems,
        speechFeedback: isTurkish
            ? 'Şu ürünleri sepetinize ekleyemedim: ${failedItems.join(", ")}.'
            : 'Could not add the following items: ${failedItems.join(", ")}.',
        success: false,
      );
    }

    return VoiceCommandResult(
      actionType: VoiceActionType.unknown,
      speechFeedback: isTurkish
          ? 'Hangi ürünü eklemek istediğinizi anlayamadım.'
          : 'Could not understand which product you wanted to add.',
      success: false,
    );
  }

  // ==========================================
  // PARÇALAMA, SAYI VE MORFOLOJİK AYRIŞTIRMA
  // ==========================================

  /// "2 gofret ve 1 kola ekle" -> ["2 gofret", "1 kola ekle"]
  static List<String> _splitCompoundSegments(String cmd, {required bool isTurkish}) {
    final splitRegex = isTurkish
        ? RegExp(r'\s+(?:ve|ile|ayrıca|hem de|artı|,)\s+', caseSensitive: false)
        : RegExp(r'\s+(?:and|plus|,)\s+', caseSensitive: false);

    return cmd.split(splitRegex).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  /// Bir alt parçadan miktar (quantity) ve temiz ürün adını çıkarır.
  static ({int quantity, String query}) _extractQuantityAndProductQuery(String segment, {required bool isTurkish}) {
    String s = segment.toLowerCase().trim();

    // Eylem kelimelerini temizle
    final actionWords = isTurkish
        ? ['ekle', 'koy', 'at', 'ilave et', 'al', 'sepetle', 'sepete', 'istiyorum', 'bana', 'lazım', 'lütfen']
        : ['add', 'put', 'insert', 'to cart', 'into cart', 'want', 'please', 'for me'];

    for (var w in actionWords) {
      s = s.replaceAll(w, ' ');
    }

    int quantity = 1;

    // 1. Rakam ile yazılmış sayıyı kontrol et ("2", "3")
    final numMatch = RegExp(r'\b(\d+)\b').firstMatch(s);
    if (numMatch != null) {
      quantity = int.tryParse(numMatch.group(1) ?? '1') ?? 1;
      s = s.replaceFirst(numMatch.group(0)!, ' ');
    } else {
      // 2. Yazı ile yazılmış sayıyı kontrol et ("iki", "üç", "two")
      final numDict = isTurkish ? _trNumbers : _enNumbers;
      for (var entry in numDict.entries) {
        final regex = RegExp('\\b${entry.key}\\b');
        if (regex.hasMatch(s)) {
          quantity = entry.value;
          s = s.replaceFirst(regex, ' ');
          break;
        }
      }
    }

    // Birim kelimelerini temizle ("tane", "adet", "paket")
    final unitDict = isTurkish ? _trUnits : _enUnits;
    for (var u in unitDict) {
      s = s.replaceAll(RegExp('\\b$u\\b'), ' ');
    }

    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return (quantity: max(1, quantity), query: s);
  }

  // ==========================================
  // TÜRKÇE KÖK BULMA & AKILLI ÜRÜN EŞLEŞTİRME
  // ==========================================

  /// Türkçe çekim eklerini (belirtme, yönelme, ayrılma, çoğul) ve ünsüz yumuşamasını
  /// çözen hafif ve hızlı morfolojik normalizasyon.
  static String stemTurkishWord(String word) {
    String w = word.toLowerCase().trim();
    if (w.length <= 2) return w;

    // Çoğul eki: -ler, -lar
    if (w.endsWith('ler') || w.endsWith('lar')) {
      w = w.substring(0, w.length - 3);
    }
    // Ayrılma durumu: -den, -dan, -ten, -tan
    if (w.endsWith('den') || w.endsWith('dan') || w.endsWith('ten') || w.endsWith('tan')) {
      w = w.substring(0, w.length - 3);
    }
    // Bulunma durumu: -de, -da, -te, -ta
    if (w.endsWith('de') || w.endsWith('da') || w.endsWith('te') || w.endsWith('ta')) {
      w = w.substring(0, w.length - 2);
    }
    // Yönelme durumu: -ye, -ya
    if (w.endsWith('ye') || w.endsWith('ya')) {
      w = w.substring(0, w.length - 2);
    }
    // Belirtme durumu: -yi, -yı, -yu, -yü
    if (w.endsWith('yi') || w.endsWith('yı') || w.endsWith('yu') || w.endsWith('yü')) {
      w = w.substring(0, w.length - 2);
    } else if (w.length > 3 && (w.endsWith('i') || w.endsWith('ı') || w.endsWith('u') || w.endsWith('ü'))) {
      w = w.substring(0, w.length - 1);
    }

    // Ünsüz yumuşaması geri alma (ekmeğ -> ekmek)
    if (w.endsWith('ğ')) {
      w = '${w.substring(0, w.length - 1)}k';
    } else if (w.endsWith('b')) {
      w = '${w.substring(0, w.length - 1)}p';
    } else if (w.endsWith('c')) {
      w = '${w.substring(0, w.length - 1)}ç';
    } else if (w.endsWith('d')) {
      w = '${w.substring(0, w.length - 1)}t';
    }

    return w;
  }

  /// Tüm katalog içerisinde en yüksek puanı alan ürünü bulur
  static Product? _findProductByName(String query, {required bool isTurkish}) {
    final cleanQuery = query.toLowerCase().trim();
    if (cleanQuery.isEmpty) return null;

    final queryWords = cleanQuery.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final stemmedQueryWords = isTurkish
        ? queryWords.map(stemTurkishWord).toList()
        : queryWords;

    Product? bestMatch;
    double highestScore = 0.0;

    for (var product in DatabaseService.products) {
      double score = 0.0;
      final targetName = (isTurkish ? product.turkishName : product.name).toLowerCase();
      final altName = (isTurkish ? product.name : product.turkishName).toLowerCase();
      final category = (isTurkish ? product.turkishCategory : product.category).toLowerCase();

      // 1. Tam eşleşme (Tam puan)
      if (targetName == cleanQuery || altName == cleanQuery) {
        score += 120.0;
      }

      // 2. Alt metin (Substring) eşleşmesi
      if (targetName.contains(cleanQuery) || altName.contains(cleanQuery)) {
        score += 45.0;
      }

      final prodWords = targetName.split(RegExp(r'[\s\-_]+')).where((w) => w.isNotEmpty).toList();
      final stemmedProdWords = isTurkish
          ? prodWords.map(stemTurkishWord).toList()
          : prodWords;

      // 3. Kelime bazlı ve kök bazlı kesişim puanı
      for (int i = 0; i < queryWords.length; i++) {
        final qw = queryWords[i];
        final sqw = stemmedQueryWords[i];

        for (int j = 0; j < prodWords.length; j++) {
          final pw = prodWords[j];
          final spw = stemmedProdWords[j];

          if (qw == pw) {
            score += 30.0;
          } else if (sqw == spw) {
            score += 25.0; // Kök eşleşmesi (örn: ekmeği -> ekmek)
          } else if (pw.startsWith(qw) || qw.startsWith(pw)) {
            score += 15.0;
          } else if (spw.startsWith(sqw) || sqw.startsWith(spw)) {
            score += 10.0;
          }
        }
      }

      // 4. Kategori puanı
      if (category.contains(cleanQuery)) {
        score += 20.0;
      }

      // 5. Dice Similarity (Bulanık Benzerlik)
      final diceSim = StringSimilarity.calculateDiceSimilarity(cleanQuery, targetName);
      score += diceSim * 25.0;

      if (score > highestScore) {
        highestScore = score;
        bestMatch = product;
      }
    }

    // Eşik değer kontrolü
    return (highestScore >= 12.0) ? bestMatch : null;
  }

  /// Tekil ürün kontrolü
  static bool _matchProduct(String query, Product product, {required bool isTurkish}) {
    final clean = query.toLowerCase().trim();
    if (clean.isEmpty) return false;

    final targetName = (isTurkish ? product.turkishName : product.name).toLowerCase();
    if (targetName.contains(clean)) return true;

    final stemmedQuery = isTurkish ? stemTurkishWord(clean) : clean;
    final stemmedTarget = isTurkish ? stemTurkishWord(targetName) : targetName;
    if (stemmedTarget.contains(stemmedQuery)) return true;

    return StringSimilarity.calculateDiceSimilarity(clean, targetName) > 0.4;
  }
}
