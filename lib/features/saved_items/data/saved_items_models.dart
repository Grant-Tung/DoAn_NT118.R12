/// Model bộ sưu tập đã lưu.
/// Backend: `GET/POST /v1/api/saved-categories`,
/// `GET /v1/api/saved-places/overview`, `GET /saved-places/recent`,
/// `POST /v1/api/saved-places` {placeId, categoryId, note},
/// `POST /v1/api/saved-places/remove` {placeId}
/// (`backend/app/routers/system.py`, `schemas_system.py`).
/// LƯU Ý: backend KHÔNG có endpoint đổi tên/xóa danh mục, cũng KHÔNG có
/// endpoint chuyển danh mục của 1 địa điểm đã lưu — chuyển danh mục được
/// thực hiện bằng remove + save lại (xem `SavedItemsRepository.movePlace`).
/// `SavedPlaceOut` chỉ có placeId — tên/ảnh địa điểm được tra từ danh
/// sách địa điểm của Explore khi hiển thị.
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class SavedCategory {
  const SavedCategory({
    required this.id,
    required this.name,
    this.createdAt,
  });

  final String id;
  final String name;
  final DateTime? createdAt;

  factory SavedCategory.fromJson(Map<String, dynamic> json) => SavedCategory(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}

class SavedPlaceEntry {
  const SavedPlaceEntry({
    required this.id,
    required this.placeId,
    this.categoryId,
    this.note,
    this.createdAt,
  });

  final String id;
  final String placeId;
  final String? categoryId;
  final String? note;
  final DateTime? createdAt;

  factory SavedPlaceEntry.fromJson(Map<String, dynamic> json) =>
      SavedPlaceEntry(
        id: json['id'] as String? ?? '',
        placeId: json['placeId'] as String? ?? '',
        categoryId: json['categoryId'] as String?,
        note: json['note'] as String?,
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}

class SavedCategoryCount {
  const SavedCategoryCount({
    required this.categoryId,
    this.categoryName,
    required this.count,
  });

  final String? categoryId;
  final String? categoryName;
  final int count;

  factory SavedCategoryCount.fromJson(Map<String, dynamic> json) =>
      SavedCategoryCount(
        categoryId: json['categoryId'] as String?,
        categoryName: json['categoryName'] as String?,
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

class SavedOverview {
  const SavedOverview({required this.total, this.byCategory = const []});

  final int total;
  final List<SavedCategoryCount> byCategory;

  factory SavedOverview.fromJson(Map<String, dynamic> json) {
    final raw = json['byCategory'];
    final list = raw is List ? raw : const [];
    return SavedOverview(
      total: (json['total'] as num?)?.toInt() ?? 0,
      byCategory: list
          .whereType<Map<String, dynamic>>()
          .map(SavedCategoryCount.fromJson)
          .toList(),
    );
  }
}
