import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
import 'saved_items_models.dart';

abstract interface class SavedItemsRepository {
  Future<List<SavedCategory>> listCategories();
  Future<SavedCategory> createCategory(String name);

  /// Đổi tên danh mục, lưu trên máy (`tp_v1_saved_categories`) nên
  /// tắt/mở lại app vẫn giữ tên mới, kể cả danh mục mẫu.
  Future<SavedCategory> renameCategory(String categoryId, String name);

  /// Xóa danh mục khỏi máy; địa điểm trong danh mục chuyển về
  /// chưa phân loại thay vì bị bỏ lưu.
  Future<void> deleteCategory(String categoryId);
  Future<SavedOverview> overview();
  Future<List<SavedPlaceEntry>> recent();

  /// Lưu địa điểm (có thể kèm danh mục + ghi chú). Trùng → 409.
  Future<SavedPlaceEntry> savePlace(
    String placeId, {
    String? categoryId,
    String? note,
  });

  Future<void> removePlace(String placeId);

  /// Chuyển danh mục bằng remove rồi save lại với danh mục mới.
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

  static const List<SavedCategory> _seedCategories = [
    SavedCategory(id: 'cat_mock_1', name: 'Muốn đi'),
    SavedCategory(id: 'cat_mock_2', name: 'Đã đi'),
  ];

  /// Danh mục đang hiển thị: mẫu gộp với bản đã lưu trên máy
  /// (`tp_v1_saved_categories` — danh mục tự tạo, tên đã đổi; danh mục
  /// mẫu đã xóa nằm ở danh sách ẩn của cùng key). Nạp một lần rồi giữ
  /// trong bộ nhớ để màn hình vẫn đúng khi prefs không khả dụng.
  List<SavedCategory> _categories = List.of(_seedCategories);
  bool _categoriesLoaded = false;

  Future<List<SavedCategory>> _ensureCategories() async {
    if (!_categoriesLoaded) {
      _categoriesLoaded = true;
      final merged = await _store.merged(
        LocalDemoStore.savedCategoriesKey,
        [for (final c in _seedCategories) c.toJson()],
      );
      _categories = merged
          .map(SavedCategory.fromJson)
          .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
          .toList();
    }
    return List.of(_categories);
  }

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
    return _ensureCategories();
  }

  @override
  Future<SavedCategory> createCategory(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await _ensureCategories();
    final item = SavedCategory(id: LocalDemoStore.newUserId(), name: name);
    _categories.insert(0, item);
    await _store.upsert(LocalDemoStore.savedCategoriesKey, item.toJson());
    return item;
  }

  @override
  Future<SavedCategory> renameCategory(String categoryId, String name) async {
    await _ensureCategories();
    final index = _categories.indexWhere((c) => c.id == categoryId);
    if (index < 0) throw StateError('Không tìm thấy danh mục.');
    final renamed = _categories[index].copyWith(name: name);
    _categories[index] = renamed;
    // Ghi đè theo id: danh mục mẫu cũng giữ tên mới sau khi mở lại app.
    await _store.upsert(LocalDemoStore.savedCategoriesKey, renamed.toJson());
    return renamed;
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await _ensureCategories();
    _categories.removeWhere((c) => c.id == categoryId);
    for (var i = 0; i < _entries.length; i++) {
      if (_entries[i].categoryId == categoryId) {
        _entries[i] = _entries[i].copyWith(clearCategory: true);
      }
    }
    await _store.removeById(LocalDemoStore.savedCategoriesKey, categoryId);
    // Danh mục mẫu không nằm trong danh sách đã lưu nên ghi vào danh
    // sách ẩn, mở lại app không hiện lại.
    if (_seedCategories.any((c) => c.id == categoryId)) {
      await _store.hideSeed(LocalDemoStore.savedCategoriesKey, categoryId);
    }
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
    await _ensureCategories();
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
  RemoteSavedItemsRepository(this._dioClient, {LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final DioClient _dioClient;

  /// Lớp phủ trên máy cho đổi tên/xóa danh mục
  /// (`tp_v1_saved_categories`): tên đã đổi thắng tên server, danh mục
  /// đã xóa bị ẩn khỏi danh sách hiển thị.
  final LocalDemoStore _store;

  @override
  Future<List<SavedCategory>> listCategories() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.savedCategories,
      queryParameters: const {'limit': 50},
    );
    final server = _parseCategories(res.data);
    final merged = await _store.merged(LocalDemoStore.savedCategoriesKey, [
      for (final c in server) c.toJson(),
    ]);
    return merged
        .map(SavedCategory.fromJson)
        .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
        .toList();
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
  Future<SavedCategory> renameCategory(String categoryId, String name) async {
    final renamed = SavedCategory(id: categoryId, name: name);
    await _store.upsert(LocalDemoStore.savedCategoriesKey, renamed.toJson());
    return renamed;
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await _store.removeById(LocalDemoStore.savedCategoriesKey, categoryId);
    await _store.hideSeed(LocalDemoStore.savedCategoriesKey, categoryId);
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
    final serverEntries = <SavedPlaceEntry>[];
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.savedPlacesRecent,
        queryParameters: const {'limit': 50},
      );
      serverEntries.addAll(_parseEntries(res.data));
    } catch (_) {}
    final local = await _store.readList(LocalDemoStore.savedKey);
    final localEntries = <SavedPlaceEntry>[
      for (final item in local)
        if (item['id'] is String && (item['id'] as String).isNotEmpty)
          SavedPlaceEntry(
            id: 'saved_${item['id']}',
            placeId: item['id'] as String,
            note: item['kind'] == 'food' ? 'Quán ăn đã lưu' : null,
          ),
    ];
    final result = <SavedPlaceEntry>[];
    final seen = <String>{};
    for (final e in [...localEntries, ...serverEntries]) {
      if (seen.add(e.placeId)) result.add(e);
    }
    return result;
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
    await _store.removeById(LocalDemoStore.savedKey, placeId);
    try {
      await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.savedPlacesRemove,
        data: {'placeId': placeId},
      );
    } catch (_) {}
  }

  @override
  Future<SavedPlaceEntry> movePlace(String placeId, String? categoryId) async {
    // Chuyển danh mục bằng remove rồi save lại với danh mục mới.
    await removePlace(placeId);
    return savePlace(placeId, categoryId: categoryId);
  }
}

final savedItemsRepositoryProvider = Provider<SavedItemsRepository>((ref) {
  if (EnvConfig.useMock) return MockSavedItemsRepository();
  return RemoteSavedItemsRepository(ref.watch(dioClientProvider));
});
