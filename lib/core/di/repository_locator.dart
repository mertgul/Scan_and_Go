import '../../domain/repositories/i_product_repository.dart';
import '../../domain/repositories/i_receipt_repository.dart';
import '../../domain/repositories/i_store_repository.dart';
import '../../domain/repositories/i_coupon_repository.dart';
import '../../domain/repositories/i_shared_cart_repository.dart';
import '../../domain/repositories/i_shared_list_repository.dart';
import '../../data/repositories/product_repository_impl.dart';
import '../../data/repositories/receipt_repository_impl.dart';
import '../../data/repositories/store_repository_impl.dart';
import '../../data/repositories/coupon_repository_impl.dart';
import '../../data/repositories/shared_cart_repository_impl.dart';
import '../../data/repositories/shared_list_repository_impl.dart';

/// Clean Architecture Katman Servis Konteyneri ve Bağımlılık Yöneticisi (Dependency Injection / Service Locator).
/// Tüm repository örneklerini tek bir çatı altında yönetir ve testlerde kolay mocklanabilirlik sağlar.
class RepositoryLocator {
  static IProductRepository? _productRepository;
  static IReceiptRepository? _receiptRepository;
  static IStoreRepository? _storeRepository;
  static ICouponRepository? _couponRepository;
  static ISharedCartRepository? _sharedCartRepository;
  static ISharedListRepository? _sharedListRepository;

  static IProductRepository get productRepository =>
      _productRepository ??= ProductRepositoryImpl();

  static IReceiptRepository get receiptRepository =>
      _receiptRepository ??= ReceiptRepositoryImpl();

  static IStoreRepository get storeRepository =>
      _storeRepository ??= StoreRepositoryImpl();

  static ICouponRepository get couponRepository =>
      _couponRepository ??= CouponRepositoryImpl();

  static ISharedCartRepository get sharedCartRepository =>
      _sharedCartRepository ??= SharedCartRepositoryImpl();

  static ISharedListRepository get sharedListRepository =>
      _sharedListRepository ??= SharedListRepositoryImpl();

  /// Özel veya mock repository implementasyonları enjekte etmek için (Birim testleri için ideal)
  static void register({
    IProductRepository? productRepo,
    IReceiptRepository? receiptRepo,
    IStoreRepository? storeRepo,
    ICouponRepository? couponRepo,
    ISharedCartRepository? sharedCartRepo,
    ISharedListRepository? sharedListRepo,
  }) {
    if (productRepo != null) _productRepository = productRepo;
    if (receiptRepo != null) _receiptRepository = receiptRepo;
    if (storeRepo != null) _storeRepository = storeRepo;
    if (couponRepo != null) _couponRepository = couponRepo;
    if (sharedCartRepo != null) _sharedCartRepository = sharedCartRepo;
    if (sharedListRepo != null) _sharedListRepository = sharedListRepo;
  }

  /// Tüm kayıtlı bağımlılıkları sıfırlar
  static void reset() {
    _productRepository = null;
    _receiptRepository = null;
    _storeRepository = null;
    _couponRepository = null;
    _sharedCartRepository = null;
    _sharedListRepository = null;
  }
}
