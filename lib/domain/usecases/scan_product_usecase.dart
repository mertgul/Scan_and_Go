import '../../models/product.dart';
import '../repositories/i_product_repository.dart';

/// Barkod tarama ve ürün çözümleme iş mantığını yöneten Use Case.
class ScanProductUseCase {
  final IProductRepository _repository;

  ScanProductUseCase(this._repository);

  Future<Product?> execute(String barcode) async {
    final cleanBarcode = barcode.trim();
    if (cleanBarcode.isEmpty) return null;
    return await _repository.getProductByBarcode(cleanBarcode);
  }
}
