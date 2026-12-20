import '../models/product.dart';
import '../mock/mock_seed_products.dart';

/// Legacy export bridge for default products catalog.
/// The source of truth is now isolated in `lib/mock/mock_seed_products.dart`.
final List<Product> defaultProducts = mockSeedProducts;
