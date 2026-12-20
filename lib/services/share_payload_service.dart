import 'dart:convert';

/// Paylaşım kodlarının (alışveriş listesi, favoriler, grup daveti) tipleri.
enum SharePayloadType { shoppingList, favorites, groupInvite }

/// Paylaşılan bir listedeki tek bir ürün kalemi.
class SharePayloadItem {
  final String barcode;
  final int quantity;

  const SharePayloadItem({required this.barcode, this.quantity = 1});
}

/// QR / metin / pano üzerinden taşınan sürümlenmiş paylaşım paketi.
class SharePayload {
  final SharePayloadType type;
  final List<SharePayloadItem> items;
  final String? groupCode;

  const SharePayload({
    required this.type,
    this.items = const [],
    this.groupCode,
  });
}

/// Liste, favori ve grup davetlerini kısa, sürümlenmiş kodlara çevirir.
///
/// Formatlar:
/// - Alışveriş listesi: `SGL1.<base64url>`
/// - Favoriler: `SGF1.<base64url>`
/// - Grup daveti: `SGGRP1.<KOD>`
///
/// Paket içinde yalnızca barkod ve adet taşınır. Fiyat, kullanıcı kimliği veya
/// ödeme bilgisi gönderilmez; alıcı taraf güncel fiyatı katalogdan çözer.
class SharePayloadService {
  static const String listPrefix = 'SGL1.';
  static const String favoritesPrefix = 'SGF1.';
  static const String groupPrefix = 'SGGRP1.';

  /// QR okunabilirliğini korumak için üst sınır.
  static const int maxItems = 100;

  static const int _version = 1;
  static const int _maxEncodedLength = 4096;

  static final RegExp _listTokenPattern =
      RegExp(r'SGL1\.[A-Za-z0-9_-]+=*');
  static final RegExp _favoritesTokenPattern =
      RegExp(r'SGF1\.[A-Za-z0-9_-]+=*');
  static final RegExp _groupTokenPattern =
      RegExp(r'SGGRP1\.[A-Za-z0-9]{4,12}');

  /// Alışveriş listesini paylaşılabilir koda çevirir.
  static String encodeShoppingList(Iterable<SharePayloadItem> items) {
    final merged = <String, int>{};
    for (final item in items) {
      final barcode = item.barcode.trim();
      if (barcode.isEmpty) continue;
      final quantity = item.quantity.clamp(1, 99);
      merged[barcode] = (merged[barcode] ?? 0) + quantity;
    }

    return _encode({
      'v': _version,
      't': 'list',
      'items': merged.entries
          .take(maxItems)
          .map((entry) => {'b': entry.key, 'q': entry.value})
          .toList(),
    });
  }

  /// Favori ürün barkodlarını paylaşılabilir koda çevirir.
  static String encodeFavorites(Iterable<String> barcodes) {
    final unique = <String>[];
    for (final barcode in barcodes) {
      final trimmed = barcode.trim();
      if (trimmed.isEmpty || unique.contains(trimmed)) continue;
      unique.add(trimmed);
      if (unique.length >= maxItems) break;
    }

    return _encode({
      'v': _version,
      't': 'favorites',
      'items': unique.map((barcode) => {'b': barcode}).toList(),
    });
  }

  /// Grup sepeti / ortak liste davet kodunu QR formatına çevirir.
  static String encodeGroupInvite(String code) {
    return '$groupPrefix${normalizeGroupCode(code)}';
  }

  /// Gelen metnin içinden geçerli bir paylaşım paketi çıkarır.
  ///
  /// WhatsApp'tan kopyalanan tüm mesaj da kabul edilir; metin içindeki ilk
  /// geçerli kod otomatik olarak bulunur.
  static SharePayload? decode(String? raw) {
    final token = extractToken(raw);
    if (token == null) return null;

    if (token.startsWith(groupPrefix)) {
      final code = token.substring(groupPrefix.length).trim().toUpperCase();
      if (!RegExp(r'^[A-Z0-9]{4,12}$').hasMatch(code)) return null;
      return SharePayload(type: SharePayloadType.groupInvite, groupCode: code);
    }

    try {
      final encoded = token.substring(token.indexOf('.') + 1);
      final jsonText = utf8.decode(base64Url.decode(base64Url.normalize(encoded)));
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['v'] != _version) return null;

      final typeValue = decoded['t'];
      final rawItems = decoded['items'];
      if (rawItems is! List) return null;

      final items = <SharePayloadItem>[];
      for (final entry in rawItems.take(maxItems)) {
        if (entry is! Map) continue;
        final barcode = (entry['b'] ?? '').toString().trim();
        if (barcode.isEmpty) continue;
        final quantity = (entry['q'] as num?)?.toInt() ?? 1;
        items.add(SharePayloadItem(
          barcode: barcode,
          quantity: quantity.clamp(1, 99),
        ));
      }
      if (items.isEmpty) return null;

      if (typeValue == 'list') {
        return SharePayload(type: SharePayloadType.shoppingList, items: items);
      }
      if (typeValue == 'favorites') {
        return SharePayload(
          type: SharePayloadType.favorites,
          items: items.map((item) => SharePayloadItem(barcode: item.barcode)).toList(),
        );
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  /// Metin içindeki paylaşım kodunu (varsa) döndürür.
  static String? extractToken(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty || text.length > _maxEncodedLength) return null;

    final listMatch = _listTokenPattern.firstMatch(text);
    if (listMatch != null) return listMatch.group(0);

    final favoritesMatch = _favoritesTokenPattern.firstMatch(text);
    if (favoritesMatch != null) return favoritesMatch.group(0);

    final groupMatch = _groupTokenPattern.firstMatch(text);
    if (groupMatch != null) return groupMatch.group(0);

    return null;
  }

  /// Grup kodlarını tek biçime getirir.
  static String normalizeGroupCode(String code) => code.trim().toUpperCase();

  static String _encode(Map<String, dynamic> payload) {
    final jsonText = jsonEncode(payload);
    final encoded = base64Url.encode(utf8.encode(jsonText)).replaceAll('=', '');
    final prefix = payload['t'] == 'favorites' ? favoritesPrefix : listPrefix;
    return '$prefix$encoded';
  }
}
