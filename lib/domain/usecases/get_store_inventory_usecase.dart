import '../repositories/i_store_repository.dart';

/// Mağaza içi envanter ve şube stok kontrol iş mantığını yöneten Clean Architecture Use Case.
class GetStoreInventoryUseCase {
  final IStoreRepository _repository;

  GetStoreInventoryUseCase(this._repository);

  Future<Map<String, Map<String, dynamic>>> execute(String storeId) async {
    if (storeId.trim().isEmpty) return {};
    return await _repository.getStoreInventory(storeId.trim());
  }
}
