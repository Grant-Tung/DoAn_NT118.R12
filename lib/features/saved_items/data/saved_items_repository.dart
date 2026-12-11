import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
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
  MockSavedItemsRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  /// Kho demo trên máy: quán ăn đã lưu ở màn Ăn uống/chi tiết quán nằm
  /// trong `tp_v1_saved` (entry `{id: foodId, kind: 'food', ...}`) và
  /// được gộp vào [recent]/[overview] để màn Đã lưu thấy cả quán.
  final LocalDemoStore _store;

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
    // Quán ăn mẫu đã lưu (demo): để màn Đã lưu/Bản đồ có sẵn cả địa
    // điểm lẫn quán ăn ngay lần mở đầu, lọc theo loại không trống.
    // placeId là foodId trong MockCatalog, note đánh dấu quán ăn.
    SavedPlaceEntry(id: 'sp_mock_4', placeId: 'f_hn_2', note: 'Quán ăn đã lưu'),
    SavedPlaceEntry(
      id: 'sp_mock_5',
      placeId: 'f_hue_4',
      note: 'Quán ăn đã lưu',
    ),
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

  /// Entry trong bộ nhớ gộp với quán đã lưu ở `tp_v1_saved`
  /// (placeId = foodId, chưa phân loại). Khử trùng theo placeId để
  /// địa điểm mẫu `sp_mock_1..3` vẫn hiện đúng một lần như cũ.
  Future<List<SavedPlaceEntry>> _mergedEntries() async {
    final local = await _store.readList(LocalDemoStore.savedKey);
    final seen = <String>{};
    final result = <SavedPlaceEntry>[];
    for (final item in local) {
      final id = item['id'];
      if (id is! String || id.isEmpty || !seen.add(id)) continue;
      result.add(
        SavedPlaceEntry(
          id: 'saved_$id',
          placeId: id,
          note: item['kind'] == 'food' ? 'Quán ăn đã lưu' : null,
        ),
      );
    }
    for (final e in _entries) {
      if (seen.add(e.placeId)) result.add(e);
    }
    return result;
  }

  @override
  Future<SavedOverview> overview() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final entries = await _mergedEntries();
    final counts = <String?, int>{};
    for (final e in entries) {
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
    }
    return SavedOverview(
      total: entries.length,
      byCategory: counts.entries
          .map(
            (e) => SavedCategoryCount(
              categoryId: e.key,
              categoryName: e.key == null
                  ? null
                  : _categories.where((c) => c.id == e.key).firstOrNull?.name,
              count: e.value,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<List<SavedPlaceEntry>> recent() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _mergedEntries();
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
    // Quán đã lưu nằm trong tp_v1_saved — bỏ lưu ở màn Bộ sưu tập
    // cũng phải xóa khỏi đó để tim ở màn Ăn uống tắt theo.
    await _store.removeById(LocalDemoStore.savedKey, placeId);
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
