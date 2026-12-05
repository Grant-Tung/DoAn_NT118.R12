import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';

/// Ảnh của 1 địa điểm — khớp `LocationImageOut` backend
/// (`GET/POST /v1/api/location-images`).
///
/// Ảnh server trả dạng `/uploads/places/<file>` — khi hiển thị cần nối
/// API base URL (xem ghi chú wiring ở cuối file provider).
class LocationImage {
  const LocationImage({
    required this.id,
    required this.placeId,
    required this.url,
    required this.userId,
    this.createdAt,
  });

  final String id;
  final String placeId;

  /// URL ảnh (thường dạng tương đối `/uploads/places/...`).
  final String url;
  final String userId;
  final DateTime? createdAt;

  factory LocationImage.fromJson(Map<String, dynamic> json) => LocationImage(
    id: json['id'] as String? ?? '',
    placeId: json['placeId'] as String? ?? '',
    url: json['url'] as String? ?? '',
    userId: json['userId'] as String? ?? '',
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}

abstract interface class LocationImagesRepository {
  /// Danh sách ảnh (lọc theo `placeId` nếu có).
  Future<List<LocationImage>> listLocationImages({
    String? placeId,
    int limit = 50,
  });

  /// Thêm ảnh cho 1 địa điểm (multipart `file` + `placeId`).
  /// Trả về bản ghi ảnh server đã lưu (`{url}` dạng `/uploads/...`).
  Future<LocationImage> uploadLocationImage({
    required String placeId,
    required XFile file,
  });
}

List<LocationImage> _parseImages(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(LocationImage.fromJson)
      .toList();
}

class MockLocationImagesRepository implements LocationImagesRepository {
  final List<LocationImage> _images = [];

  @override
  Future<List<LocationImage>> listLocationImages({
    String? placeId,
    int limit = 50,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final items = placeId == null
        ? _images
        : _images.where((i) => i.placeId == placeId).toList();
    return items.take(limit).toList();
  }

  @override
  Future<LocationImage> uploadLocationImage({
    required String placeId,
    required XFile file,
  }) async {
    final image = LocationImage(
      id: 'li_mock_${_images.length + 1}',
      placeId: placeId,
      url: file.path,
      userId: 'me',
      createdAt: DateTime.now(),
    );
    _images.insert(0, image);
    return image;
  }
}

class RemoteLocationImagesRepository implements LocationImagesRepository {
  RemoteLocationImagesRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<LocationImage>> listLocationImages({
    String? placeId,
    int limit = 50,
  }) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.locationImages,
      queryParameters: {
        if (placeId != null) 'placeId': placeId,
        'limit': limit,
      },
    );
    return _parseImages(res.data);
  }

  @override
  Future<LocationImage> uploadLocationImage({
    required String placeId,
    required XFile file,
  }) async {
    final form = FormData.fromMap({
      'placeId': placeId,
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.name.isNotEmpty ? file.name : 'photo.jpg',
        contentType: uploadContentType(file.name.isNotEmpty ? file.name : 'photo.jpg'),
      ),
    });
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.locationImages,
      data: form,
    );
    return LocationImage.fromJson(res.data ?? const {});
  }
}

final locationImagesRepositoryProvider =
    Provider<LocationImagesRepository>((ref) {
      if (EnvConfig.useMock) return MockLocationImagesRepository();
      return RemoteLocationImagesRepository(ref.watch(dioClientProvider));
    });
