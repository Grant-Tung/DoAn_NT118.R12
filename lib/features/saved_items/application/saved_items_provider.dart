import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/saved_items_models.dart';
import '../data/saved_items_repository.dart';

class SavedItemsState {
  const SavedItemsState({
    this.categories = const [],
    this.overview,
    this.entries = const [],
    this.isLoading = false,
    this.error,
  });

  final List<SavedCategory> categories;
  final SavedOverview? overview;
  final List<SavedPlaceEntry> entries;
  final bool isLoading;
  final String? error;

  SavedItemsState copyWith({
    List<SavedCategory>? categories,
    SavedOverview? overview,
    List<SavedPlaceEntry>? entries,
    bool? isLoading,
    String? error,
  }) => SavedItemsState(
    categories: categories ?? this.categories,
    overview: overview ?? this.overview,
    entries: entries ?? this.entries,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class SavedItemsNotifier extends Notifier<SavedItemsState> {
  @override
  SavedItemsState build() {
    Future.microtask(loadAll);
    return const SavedItemsState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      final categories = await repo.listCategories();
      final overview = await repo.overview();
      final rawEntries = await repo.recent();
      // Địa điểm thuộc danh mục đã xóa (không còn trong danh sách)
      // hiển thị ở "Chưa phân loại" thay vì biến mất khỏi màn hình.
      final categoryIds = categories.map((c) => c.id).toSet();
      final entries = [
        for (final e in rawEntries)
          if (e.categoryId != null && !categoryIds.contains(e.categoryId))
            e.copyWith(clearCategory: true)
          else
            e,
      ];
      state = state.copyWith(
        categories: categories,
        overview: overview,
        entries: entries,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được mục đã lưu: $e',
      );
    }
  }

  /// Tạo danh mục mới. Trả về thông báo lỗi (null khi thành công).
  Future<String?> createCategory(String name) async {
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      final created = await repo.createCategory(name);
      state = state.copyWith(
        categories: [created, ...state.categories],
      );
      return null;
    } catch (e) {
      return 'Tạo danh mục thất bại: $e';
    }
  }

  /// Đổi tên danh mục (lưu trên máy). Trả về lỗi, null khi thành công.
  Future<String?> renameCategory(String categoryId, String name) async {
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      final renamed = await repo.renameCategory(categoryId, name);
      state = state.copyWith(
        categories: [
          for (final c in state.categories)
            if (c.id == categoryId) renamed else c,
        ],
      );
      return null;
    } catch (e) {
      return 'Đổi tên danh mục thất bại: $e';
    }
  }

  /// Xóa danh mục; địa điểm trong đó chuyển về chưa phân loại.
  /// Trả về lỗi, null khi thành công.
  Future<String?> deleteCategory(String categoryId) async {
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      await repo.deleteCategory(categoryId);
      state = state.copyWith(
        categories: state.categories
            .where((c) => c.id != categoryId)
            .toList(),
        entries: [
          for (final e in state.entries)
            if (e.categoryId == categoryId)
              e.copyWith(clearCategory: true)
            else
              e,
        ],
      );
      await _refreshOverview();
      return null;
    } catch (e) {
      return 'Xóa danh mục thất bại: $e';
    }
  }

  /// Chuyển địa điểm sang danh mục khác (null = chưa phân loại).
  Future<String?> movePlace(String placeId, String? categoryId) async {
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      final moved = await repo.movePlace(placeId, categoryId);
      final entries = state.entries
          .map((e) => e.placeId == placeId ? moved : e)
          .toList();
      state = state.copyWith(entries: entries);
      await _refreshOverview();
      return null;
    } catch (e) {
      return 'Chuyển danh mục thất bại: $e';
    }
  }

  /// Bỏ lưu địa điểm.
  Future<String?> removePlace(String placeId) async {
    final repo = ref.read(savedItemsRepositoryProvider);
    try {
      await repo.removePlace(placeId);
      final entries = state.entries
          .where((e) => e.placeId != placeId)
          .toList();
      state = state.copyWith(entries: entries);
      await _refreshOverview();
      return null;
    } catch (e) {
      return 'Bỏ lưu thất bại: $e';
    }
  }

  Future<void> _refreshOverview() async {
    try {
      final overview = await ref
          .read(savedItemsRepositoryProvider)
          .overview();
      state = state.copyWith(overview: overview);
    } catch (_) {
      // Số lượng là phụ — lỗi thì giữ số cũ.
    }
  }
}

final savedItemsProvider =
    NotifierProvider<SavedItemsNotifier, SavedItemsState>(
      SavedItemsNotifier.new,
    );
