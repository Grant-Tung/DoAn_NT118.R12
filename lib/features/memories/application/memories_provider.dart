import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../data/memories_repository.dart';
import '../data/memory_models.dart';

class MemoriesState {
  const MemoriesState({
    this.photos = const [],
    this.notes = const [],
    this.isLoading = true,
  });

  final List<MemoryPhoto> photos;
  final List<MemoryNote> notes;
  final bool isLoading;

  int get doneNoteCount => notes.where((n) => n.done).length;

  MemoriesState copyWith({
    List<MemoryPhoto>? photos,
    List<MemoryNote>? notes,
    bool? isLoading,
  }) => MemoriesState(
    photos: photos ?? this.photos,
    notes: notes ?? this.notes,
    isLoading: isLoading ?? this.isLoading,
  );
}

/// Kỷ niệm của một chuyến (`tripId` rỗng = tất cả). Mọi thao tác đều ghi
/// xuống `tp_v1_memories` rồi đọc lại, nên trạng thái trên màn luôn khớp
/// dữ liệu đã lưu — mở lại app là thấy đúng như vậy.
class MemoriesNotifier extends Notifier<MemoriesState> {
  MemoriesNotifier(this.tripId);

  final String tripId;

  MemoriesRepository get _repo => ref.read(memoriesRepositoryProvider);

  @override
  MemoriesState build() {
    unawaited(Future.microtask(load));
    return const MemoriesState();
  }

  Future<void> load() async {
    final data = await _repo.load(tripId);
    state = MemoriesState(
      photos: data.photos,
      notes: data.notes,
      isLoading: false,
    );
  }

  /// Thêm các ảnh mẫu đã chọn. Trả về số ảnh đã thêm.
  Future<int> addSamplePhotos(List<String> assetPaths) async {
    for (final path in assetPaths) {
      await _repo.addSamplePhoto(tripId, path);
    }
    await load();
    return assetPaths.length;
  }

  /// Thêm ảnh từ thư viện (copy vào `user_media/`). Ảnh nào copy lỗi thì
  /// bỏ qua ảnh đó. Trả về số ảnh thêm thành công.
  Future<int> addGalleryPhotos(List<XFile> files) async {
    var added = 0;
    for (final file in files) {
      try {
        await _repo.addGalleryPhoto(tripId, file);
        added++;
      } catch (_) {
        // Bỏ qua ảnh lỗi, các ảnh còn lại vẫn thêm được.
      }
    }
    if (added > 0) await load();
    return added;
  }

  Future<void> deletePhoto(String photoId) async {
    await _repo.deletePhoto(photoId);
    await load();
  }

  Future<void> addNote(String text) async {
    if (text.trim().isEmpty) return;
    await _repo.addNote(tripId, text);
    await load();
  }

  Future<void> toggleNote(MemoryNote note) async {
    await _repo.toggleNote(note);
    await load();
  }

  Future<void> deleteNote(String noteId) async {
    await _repo.deleteNote(noteId);
    await load();
  }
}

final memoriesProvider =
    NotifierProvider.family<MemoriesNotifier, MemoriesState, String>(
      (tripId) => MemoriesNotifier(tripId),
    );
