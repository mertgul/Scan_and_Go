import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/services/share_payload_service.dart';

void main() {
  group('SharePayloadService — alışveriş listesi', () {
    test('kod üretip geri çözer, adetleri birleştirir', () {
      final code = SharePayloadService.encodeShoppingList(const [
        SharePayloadItem(barcode: '8690000000011', quantity: 2),
        SharePayloadItem(barcode: '8690000000011', quantity: 1),
        SharePayloadItem(barcode: '8690000000028', quantity: 3),
      ]);

      expect(code.startsWith(SharePayloadService.listPrefix), isTrue);

      final payload = SharePayloadService.decode(code);
      expect(payload, isNotNull);
      expect(payload!.type, SharePayloadType.shoppingList);
      expect(payload.items.length, 2);
      expect(
        payload.items.firstWhere((item) => item.barcode == '8690000000011').quantity,
        3,
      );
      expect(
        payload.items.firstWhere((item) => item.barcode == '8690000000028').quantity,
        3,
      );
    });

    test('WhatsApp mesajı içindeki kodu bulur', () {
      final code = SharePayloadService.encodeShoppingList(const [
        SharePayloadItem(barcode: '1234567890123', quantity: 1),
      ]);
      final message = '🛒 Alışveriş listem\n1x Süt\n\nİçe aktarma kodu: $code';

      final payload = SharePayloadService.decode(message);
      expect(payload?.type, SharePayloadType.shoppingList);
      expect(payload?.items.single.barcode, '1234567890123');
    });

    test('geçersiz metin ve sürüm reddedilir', () {
      expect(SharePayloadService.decode(null), isNull);
      expect(SharePayloadService.decode(''), isNull);
      expect(SharePayloadService.decode('rastgele metin'), isNull);
      expect(SharePayloadService.decode('SGL1.gecersiz'), isNull);
    });
  });

  group('SharePayloadService — favoriler ve grup daveti', () {
    test('favori barkodları tekilleştirir ve geri çözer', () {
      final code = SharePayloadService.encodeFavorites([
        '111',
        '222',
        '111',
        ' ',
      ]);

      expect(code.startsWith(SharePayloadService.favoritesPrefix), isTrue);

      final payload = SharePayloadService.decode(code);
      expect(payload?.type, SharePayloadType.favorites);
      expect(payload?.items.map((item) => item.barcode).toList(), ['111', '222']);
    });

    test('grup davet kodu büyük harfe çevrilir', () {
      final code = SharePayloadService.encodeGroupInvite('ab12cd');
      expect(code, '${SharePayloadService.groupPrefix}AB12CD');

      final payload = SharePayloadService.decode(code);
      expect(payload?.type, SharePayloadType.groupInvite);
      expect(payload?.groupCode, 'AB12CD');
    });

    test('grup daveti metin içinden de bulunur', () {
      final payload = SharePayloadService.decode(
        'Scan & Go listeme katıl. Kod: SGGRP1.XY7Z9Q',
      );
      expect(payload?.groupCode, 'XY7Z9Q');
    });

    test('100 ürün sınırını aşmaz', () {
      final barcodes = List.generate(150, (index) => '8690000${index.toString().padLeft(6, '0')}');
      final payload = SharePayloadService.decode(
        SharePayloadService.encodeFavorites(barcodes),
      );
      expect(payload!.items.length, SharePayloadService.maxItems);
    });
  });
}
