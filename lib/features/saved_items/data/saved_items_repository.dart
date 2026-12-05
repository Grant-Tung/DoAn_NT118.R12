import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'saved_items_models.dart';

abstract interface class SavedItemsRepository {
  Future<List<SavedCategory>> listCategories();
  Future<SavedCategory> createCategory(String name);
  Future<SavedOverview> overview();
  Future<List<SavedPlaceEntry>> recent();

  /// Lưu địa điểm (có thể kèm danh mục + ghi chú). Trùng → 409.
  Future<SavedPlaceEntry> savePlace(
    String placeId, {
    String? categoryId,
    String? note,
  });

  Future<void> removePlace(String placeId);

  /// Chuyển danh mục: server không có endpoint cập nhật nên thực hiện
  /// bằng remove rồi save lại với danh mục mới.
  Future<SavedPlaceEntry> movePlace(String placeId, String? categoryId);
}

List<SavedCategory> _parseCategories(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(SavedCategory.fromJson)
      .toList();
}

List<SavedPlaceEntry> _parseEntries(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(SavedPlaceEntry.fromJson)
      .toList();
}

class MockSavedItemsRepository implements SavedItemsRepository {
  final List<SavedCategory> _categories = [
    SavedCategory(id: 'cat_mock_1', name: 'Muốn đi'),
    SavedCategory(id: 'cat_mock_2', name: 'Đã đi'),
  ];

  final List<SavedPlaceEntry> _entries = [
    SavedPlaceEntry(
      id: 'sp_mock_1',
      placeId: 'p_hanoi_1',
      categoryId: 'cat_mock_1',
    ),
    SavedPlaceEntry(
      id: 'sp_mock_2',
      placeId: 'p_dalat_1',
      categoryId: 'cat_mock_1',
    ),
    SavedPlaceEntry(id: 'sp_mock_3', placeId: 'p_hue_1'),
  ];

  @override
  Future<List<SavedCategory>> listCategories() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_categories);
  }

  @override
  Future<SavedCategory> createCategory(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = SavedCategory(
      id: 'cat_mock_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
    );
    _categories.insert(0, item);
    return item;
  }

  @override
  Future<SavedOverview> overview() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final counts = <String?, int>{};
    for (final e in _entries) {
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
    }
    return SavedOverview(
      total: _entries.length,
      byCategory: counts.entries
          .map(
            (e) => SavedCategoryCount(
              categoryId: e.key,
              categoryName: e.key == null
                  ? null
                  : _categories
                        .where((c) => c.id == e.key)
                        .firstOrNull
                        ?.name,
              count: e.value,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<List<SavedPlaceEntry>> recent() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_entries);
  }

  @override
  Future<SavedPlaceEntry> savePlace(
    String placeId, {
    String? categoryId,
    String? note,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = SavedPlaceEntry(
      id: 'sp_mock_${DateTime.now().millisecondsSinceEpoch}',
      placeId: placeId,
      categoryId: categoryId,
      note: note,
    );
    _entries.insert(0, item);
    return item;
  }

  @override
  Future<void> removePlace(String placeId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    _entries.removeWhere((e) => e.placeId == placeId);
  }

  @override
  Future<SavedPlaceEntry> movePlace(String placeId, String? categoryId) async {
    await removePlace(placeId);
    return savePlace(placeId, categoryId: categoryId);
  }
}

class RemoteSavedItemsRepository implements SavedItemsRepository {
  RemoteSavedItemsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<SavedCategory>> listCategories() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.savedCategories,
      queryParameters: const {'limit': 50},
    );
    return _parseCategories(res.data);
  }

  @override
  Future<SavedCategory> createCategory(String name) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.savedCategories,
      data: {'name': name},
    );
    return SavedCategory.fromJson(res.data ?? const {});
  }

  @override
  Future<SavedOverview> overview() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.savedPlacesOverview,
    );
    return SavedOverview.fromJson(res.data ?? const {});
  }

  @override
  Future<List<SavedPlaceEntry>> recent() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.savedPlacesRecent,
      queryParameters: const {'limit': 50},
    );
    return _parseEntries(res.data);
  }

  @override
  Future<SavedPlaceEntry> savePlace(
    String placeId, {
    String? categoryId,
    String? note,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.savedPlaces,
      data: {
        'placeId': placeId,
        if (categoryId != null) 'categoryId': categoryId,
        if (note != null) 'note': note,
      },
    );
    return SavedPlaceEntry.fromJson(res.data ?? const {});
  }

  @override
  Future<void> removePlace(String placeId) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.savedPlacesRemove,
      data: {'placeId': placeId},
    );
  }

  @override
  Future<SavedPlaceEntry> movePlace(String placeId, String? categoryId) async {
    // Server không có endpoint cập nhật danh mục — remove rồi save lại.
    await removePlace(placeId);
    return savePlace(placeId, categoryId: categoryId);
  }
}

final savedItemsRepositoryProvider = Provider<SavedItemsRepository>((ref) {
  if (EnvConfig.useMock) return MockSavedItemsRepository();
  return RemoteSavedItemsRepository(ref.watch(dioClientProvider));
});
