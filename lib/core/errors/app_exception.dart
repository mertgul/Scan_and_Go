/// Uygulama genelinde kullanılan merkezi hata ve exception modelleri.
abstract class AppException implements Exception {
  final String message;
  final String? code;
  final dynamic details;

  AppException(this.message, {this.code, this.details});

  @override
  String toString() => 'AppException(code: $code, message: $message, details: $details)';
}

class NetworkException extends AppException {
  NetworkException(super.message, {super.code, super.details});
}

class ServerException extends AppException {
  ServerException(super.message, {super.code, super.details});
}

class CacheException extends AppException {
  CacheException(super.message, {super.code, super.details});
}

class ProductNotFoundException extends AppException {
  final String barcode;
  ProductNotFoundException(this.barcode, {String message = 'Ürün bulunamadı.'})
      : super(message, code: 'PRODUCT_NOT_FOUND', details: {'barcode': barcode});
}

class InsufficientStockException extends AppException {
  final String productId;
  final int availableStock;
  final int requestedStock;

  InsufficientStockException({
    required this.productId,
    required this.availableStock,
    required this.requestedStock,
    String message = 'Yetersiz stok.',
  }) : super(message, code: 'INSUFFICIENT_STOCK', details: {
          'productId': productId,
          'availableStock': availableStock,
          'requestedStock': requestedStock,
        });
}

class SecurityValidationException extends AppException {
  SecurityValidationException(super.message, {super.code, super.details});
}

class CartLockedException extends AppException {
  CartLockedException([super.message = 'Ortak sepet kilitlidir veya ödeme aşamasındadır.'])
      : super(code: 'CART_LOCKED');
}

