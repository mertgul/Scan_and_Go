import 'package:flutter_test/flutter_test.dart';
import 'package:scan_and_go/models/product.dart';
import 'package:scan_and_go/providers/shared_list_provider.dart';
import 'package:scan_and_go/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SharedListProvider — gerçek zamanlı veri uygulama', () {
    test('uzak veriyi kalemlere, üyelere ve duruma uygular', () {
      final provider = SharedListProvider();
      // Katalog artık mock ürünlerle dolmadığı için test ürünü açıkça tanımlanır.
      final product = Product(
        id: 'test-product-1',
        barcode: '8690000000001',
        name: 'Test Product',
        turkishName: 'Test Ürünü',
        description: 'Test',
        turkishDescription: 'Test',
        price: 10.0,
        costPrice: 6.0,
        imageUrl: '',
        category: 'Test',
        turkishCategory: 'Test',
      );
      DatabaseService.refreshProducts([product]);
      addTearDown(() => DatabaseService.refreshProducts(const []));

      provider.applyRemoteData({
        'code': 'ABC123',
        'creatorId': 'creator-1',
        'creatorName': 'Ayşe',
        'status': 'active',
        'members': [
          {'uid': 'creator-1', 'name': 'Ayşe'},
          {'uid': 'member-2', 'name': 'Mehmet'},
        ],
        'items': [
          {
            'barcode': product.barcode,
            'quantity': 2,
            'isChecked': false,
            'updatedByName': 'Mehmet',
          },
          {
            'barcode': '0000000000000',
            'quantity': 1,
            'isChecked': true,
            'updatedByName': 'Ayşe',
          },
        ],
      });

      expect(provider.members.length, 2);
      expect(provider.totalItems, 2);
      expect(provider.checkedCount, 1);
      expect(provider.remainingCount, 1);
      expect(provider.progress, 0.5);
      expect(provider.isCompleted, isFalse);
      expect(provider.isSharedMode, isTrue);
      expect(provider.findByBarcode(product.barcode)?.updatedByName, 'Mehmet');
      expect(provider.findByBarcode(product.barcode)?.product?.id, product.id);
      expect(provider.estimatedTotal, product.effectivePrice * 2);
    });

    test('tamamlandı durumunu yansıtır', () {
      final provider = SharedListProvider();

      provider.applyRemoteData({
        'status': 'completed',
        'members': const [],
        'items': const [],
      });

      expect(provider.isCompleted, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.progress, 0.0);
      expect(provider.estimatedTotal, 0.0);
    });

    test('bilinmeyen barkodlar kalem olarak korunur, ürün çözümü null döner', () {
      final provider = SharedListProvider();

      provider.applyRemoteData({
        'status': 'active',
        'items': [
          {'barcode': '9999999999999', 'quantity': 1},
        ],
      });

      expect(provider.items.single.product, isNull);
      expect(provider.estimatedTotal, 0.0);
    });
  });
}
