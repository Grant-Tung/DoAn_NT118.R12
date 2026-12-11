import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/storage/local_demo_store.dart';
import 'memory_models.dart';

/// Kho kỷ niệm chuyến đi trên máy (demo offline, không có backend).
///
/// Ảnh + ghi chú checklist cùng nằm ở `tp_v1_memories`: mục mẫu trong
/// code được gộp với mục đã lưu qua [LocalDemoStore.merged], nên thêm /
/// tick / xóa xong mở lại app vẫn còn nguyên.
class MemoriesRepository {
  MemoriesRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  /// Đọc kỷ niệm của [tripId] (rỗng = xem tất cả). Mục mẫu và mục chung
  /// (`tripId` rỗng) hiện ở mọi chuyến; mục của chuyến khác thì không.
  /// Ảnh mới nhất đứng trước, ghi chú giữ thứ tự đã thêm.
  Future<({List<MemoryPhoto> photos, List<MemoryNote> notes})> load(
    String tripId,
  ) async {
    final merged = await _store.merged(LocalDemoStore.memoriesKey, [
      for (final photo in kSeedMemoryPhotos) photo.toJson(),
      for (final note in kSeedMemoryNotes) note.toJson(),
    ]);
    bool visible(Map<String, dynamic> item) {
      final itemTripId = (item['tripId'] as String?) ?? '';
      return tripId.isEmpty || itemTripId.isEmpty || itemTripId == tripId;
    }

    final photos = [
      for (final item in merged)
        if (item['kind'] == 'photo' && visible(item))
          MemoryPhoto.fromJson(item),
    ]..sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
    final notes = [
      for (final item in merged)
        if (item['kind'] == 'note' && visible(item)) MemoryNote.fromJson(item),
    ];
    return (photos: photos, notes: notes);
  }

  /// Thêm một ảnh mẫu có sẵn trong app vào kỷ niệm của [tripId].
  Future<MemoryPhoto> addSamplePhoto(String tripId, String assetPath) async {
    final photo = MemoryPhoto(
      id: LocalDemoStore.newUserId(),
      tripId: tripId,
      imagePath: assetPath,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _store.upsert(LocalDemoStore.memoriesKey, photo.toJson());
    return photo;
  }

  /// Thêm ảnh chọn từ thư viện: copy file vào `user_media/` rồi chỉ lưu
  /// đường dẫn tương đối vào JSON. Copy lỗi thì ném lỗi để UI báo, không
  /// lưu đường dẫn tuyệt đối của thư viện (mở lại app sẽ mất).
  Future<MemoryPhoto> addGalleryPhoto(String tripId, XFile file) async {
    final relativePath = await _store.saveLocalMedia(file);
    final photo = MemoryPhoto(
      id: LocalDemoStore.newUserId(),
      tripId: tripId,
      imagePath: relativePath,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _store.upsert(LocalDemoStore.memoriesKey, photo.toJson());
    return photo;
  }

  /// Xóa một ảnh kỷ niệm của mình theo id.
  Future<void> deletePhoto(String photoId) =>
      _store.removeById(LocalDemoStore.memoriesKey, photoId);

  /// Thêm ghi chú checklist cho [tripId].
  Future<MemoryNote> addNote(String tripId, String text) async {
    final note = MemoryNote(
      id: LocalDemoStore.newUserId(),
      tripId: tripId,
      text: text.trim(),
      createdAt: DateTime.now().toIso8601String(),
    );
    await _store.upsert(LocalDemoStore.memoriesKey, note.toJson());
    return note;
  }

  /// Tick / bỏ tick một ghi chú. Ghi chú mẫu thì bản đã sửa được lưu đè
  /// lên mẫu (trùng id) nên mở lại app vẫn giữ trạng thái tick.
  Future<void> toggleNote(MemoryNote note) => _store.upsert(
    LocalDemoStore.memoriesKey,
    note.copyWith(done: !note.done).toJson(),
  );

  /// Xóa một ghi chú (của mình thì xóa hẳn, mẫu thì ẩn đi).
  Future<void> deleteNote(String noteId) =>
      _store.removeById(LocalDemoStore.memoriesKey, noteId);
}

final memoriesRepositoryProvider = Provider<MemoriesRepository>(
  (ref) => MemoriesRepository(),
);
