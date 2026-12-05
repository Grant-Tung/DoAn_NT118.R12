import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/data/explore_repository.dart';

/// URL ảnh địa điểm hiển thị được: `/uploads/...` (server trả) nối thêm
/// base URL; http(s) / asset / đường dẫn file local giữ nguyên.
String resolvePlaceImageUrl(String url) {
  if (url.startsWith('/') && EnvConfig.apiBaseUrl.isNotEmpty) {
    return '${EnvConfig.apiBaseUrl}$url';
  }
  return url;
}

/// Admin demo: tìm địa điểm + sửa mô tả/ảnh (PATCH /v1/api/places/{id}).
/// Không đụng tới bài đăng, báo cáo, user khác hay tiền/quyết toán.
abstract interface class AdminPlacesRepository {
  Future<List<PlaceSummary>> searchPlaces(String query);

  /// Chỉ sửa `description` và/hoặc `images` (null = giữ nguyên).
  /// Trả về địa điểm sau khi sửa.
  Future<PlaceSummary> updatePlace({
    required String placeId,
    String? description,
    List<String>? images,
  });
}

class MockAdminPlacesRepository implements AdminPlacesRepository {
  List<PlaceSummary>? _places;

  Future<List<PlaceSummary>> _store() async {
    _places ??= await MockExploreRepository().getPlaces();
    return _places!;
  }

  @override
  Future<List<PlaceSummary>> searchPlaces(String query) async {
    final places = await _store();
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List.of(places);
    return places.where((p) {
      return p.name.toLowerCase().contains(q) ||
          (p.originalName?.toLowerCase().contains(q) ?? false) ||
          p.city.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Future<PlaceSummary> updatePlace({
    required String placeId,
    String? description,
    List<String>? images,
  }) async {
    final places = await _store();
    final index = places.indexWhere((p) => p.id == placeId);
    if (index < 0) throw StateError('Không tìm thấy địa điểm');
    final updated = places[index].copyWith(
      description: description,
      gallery: images,
      image: images != null
          ? (images.isNotEmpty ? images.first : '')
          : null,
    );
    places[index] = updated;
    return updated;
  }
}

class RemoteAdminPlacesRepository implements AdminPlacesRepository {
  RemoteAdminPlacesRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceSummary>> searchPlaces(String query) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.placesSearch,
      queryParameters: {'q': query.trim(), 'limit': 50},
    );
    return (res.data ?? const [])
        .map((e) => PlaceSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PlaceSummary> updatePlace({
    required String placeId,
    String? description,
    List<String>? images,
  }) async {
    final data = <String, dynamic>{};
    if (description != null) data['description'] = description;
    if (images != null) data['images'] = images;
    final res = await _dioClient.dio.patch<Map<String, dynamic>>(
      '${ApiConfig.places}/$placeId',
      data: data,
    );
    return PlaceSummary.fromJson(res.data ?? const {});
  }
}

final adminPlacesRepositoryProvider = Provider<AdminPlacesRepository>((ref) {
  if (EnvConfig.useMock) return MockAdminPlacesRepository();
  return RemoteAdminPlacesRepository(ref.watch(dioClientProvider));
});
