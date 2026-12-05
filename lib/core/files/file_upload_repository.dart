import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';

/// 1 file đã upload — khớp response `POST /v1/api/files/upload-multiple`
/// (`{url, fileId}` cho mỗi file).
class UploadedFile {
  const UploadedFile({required this.url, required this.fileId});

  /// URL file (dạng `/uploads/...` — cần nối API base URL khi hiển thị).
  final String url;
  final String fileId;

  factory UploadedFile.fromJson(Map<String, dynamic> json) => UploadedFile(
    url: (json['url'] as String?) ?? '',
    fileId: (json['fileId'] as String?) ?? '',
  );
}

abstract interface class FileUploadRepository {
  /// Upload nhiều file 1 lần (`POST /files/upload-multiple`, multipart
  /// field `files[]`, tối đa 10 file). Trả về danh sách `{url, fileId}`.
  Future<List<UploadedFile>> uploadMultiple(List<XFile> files);
}

class MockFileUploadRepository implements FileUploadRepository {
  @override
  Future<List<UploadedFile>> uploadMultiple(List<XFile> files) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return files
        .map(
          (f) => UploadedFile(
            url: f.path,
            fileId: 'file_mock_${f.path.hashCode}',
          ),
        )
        .toList();
  }
}

class RemoteFileUploadRepository implements FileUploadRepository {
  RemoteFileUploadRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<UploadedFile>> uploadMultiple(List<XFile> files) async {
    if (files.isEmpty) return const [];
    if (files.length > 10) {
      throw ArgumentError('Tối đa 10 file mỗi lần upload');
    }
    final form = FormData.fromMap({
      'files[]': [
        for (final file in files)
          await MultipartFile.fromFile(
            file.path,
            filename: file.name.isNotEmpty ? file.name : 'file.jpg',
            contentType: uploadContentType(file.name.isNotEmpty ? file.name : 'file.jpg'),
          ),
      ],
    });
    final res = await _dioClient.dio.post<List<dynamic>>(
      ApiConfig.filesUploadMultiple,
      data: form,
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(UploadedFile.fromJson)
        .toList();
  }
}

final fileUploadRepositoryProvider = Provider<FileUploadRepository>((ref) {
  if (EnvConfig.useMock) return MockFileUploadRepository();
  return RemoteFileUploadRepository(ref.watch(dioClientProvider));
});
