import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'file_upload_repository.dart';

/// State upload nhiều file (`POST /files/upload-multiple`).
class FileUploadState {
  const FileUploadState({
    this.uploaded = const [],
    this.isUploading = false,
    this.error,
  });

  final List<UploadedFile> uploaded;
  final bool isUploading;
  final String? error;

  FileUploadState copyWith({
    List<UploadedFile>? uploaded,
    bool? isUploading,
    String? error,
  }) => FileUploadState(
    uploaded: uploaded ?? this.uploaded,
    isUploading: isUploading ?? this.isUploading,
    error: error,
  );
}

class FileUploadNotifier extends Notifier<FileUploadState> {
  @override
  FileUploadState build() => const FileUploadState();

  /// Upload nhiều file, trả về danh sách file đã upload (null khi lỗi).
  Future<List<UploadedFile>?> uploadMultiple(List<XFile> files) async {
    if (files.isEmpty) return const [];
    state = state.copyWith(isUploading: true, error: null);
    try {
      final uploaded = await ref
          .read(fileUploadRepositoryProvider)
          .uploadMultiple(files);
      state = state.copyWith(
        uploaded: [...state.uploaded, ...uploaded],
        isUploading: false,
      );
      return uploaded;
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        error: 'Không tải file lên được: $e',
      );
      return null;
    }
  }

  void clear() => state = const FileUploadState();
}

final fileUploadProvider =
    NotifierProvider<FileUploadNotifier, FileUploadState>(
      FileUploadNotifier.new,
    );
