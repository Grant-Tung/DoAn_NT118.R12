import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../explore/data/explore_models.dart';
import '../data/admin_places_repository.dart';

/// Giới hạn của server (PATCH /v1/api/places/{id} — 422 khi vượt):
/// mô tả tối đa 5000 ký tự, tối đa 20 ảnh. Validate ở client để báo
/// ngay, không chờ server trả 422.
const adminPlaceMaxDescriptionLength = 5000;
const adminPlaceMaxImages = 20;

/// Rút gọn lỗi lưu thành câu ngắn thân thiện — KHÔNG hiện raw DioException
/// (dài nhiều dòng, từng gây tràn ở Auth — BAO-CAO-TEST-3 P1).
String _shortSaveError(Object e) {
  if (e is DioException) {
    final status = e.response?.statusCode;
    if (status == 403) return 'Bạn không có quyền sửa địa điểm này.';
    if (status == 404) return 'Địa điểm không còn tồn tại.';
    if (status == 422) {
      return 'Dữ liệu không hợp lệ (mô tả tối đa 5000 ký tự, tối đa 20 ảnh).';
    }
    if (status != null && status >= 500) {
      return 'Máy chủ đang lỗi, thử lại sau.';
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return 'Không kết nối được máy chủ. Thử lại sau.';
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.transformTimeout:
        return 'Không lưu được. Thử lại sau.';
    }
  }
  return 'Không lưu được. Thử lại sau.';
}

class AdminPlacesState {
  const AdminPlacesState({
    this.results = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.error,
    this.lastUpdated,
  });

  final List<PlaceSummary> results;
  final bool isLoading;
  final bool isSaving;
  final String? error;
  final PlaceSummary? lastUpdated;

  AdminPlacesState copyWith({
    List<PlaceSummary>? results,
    bool? isLoading,
    bool? isSaving,
    String? error,
    PlaceSummary? lastUpdated,
    bool clearError = false,
  }) => AdminPlacesState(
    results: results ?? this.results,
    isLoading: isLoading ?? this.isLoading,
    isSaving: isSaving ?? this.isSaving,
    error: clearError ? null : (error ?? this.error),
    lastUpdated: lastUpdated ?? this.lastUpdated,
  );
}

class AdminPlacesNotifier extends Notifier<AdminPlacesState> {
  @override
  AdminPlacesState build() => const AdminPlacesState();

  Future<void> search(String query) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await ref
          .read(adminPlacesRepositoryProvider)
          .searchPlaces(query);
      state = state.copyWith(results: results, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tìm được địa điểm. Kiểm tra mạng rồi thử lại.',
      );
    }
  }

  /// Lưu mô tả/ảnh đã sửa; trả về địa điểm mới (null khi lỗi).
  /// Validate giới hạn server ở client để báo ngay thay vì chờ 422.
  Future<PlaceSummary?> updatePlace({
    required String placeId,
    String? description,
    List<String>? images,
  }) async {
    if (description != null &&
        description.length > adminPlaceMaxDescriptionLength) {
      state = state.copyWith(
        error: 'Mô tả tối đa $adminPlaceMaxDescriptionLength ký tự.',
      );
      return null;
    }
    if (images != null && images.length > adminPlaceMaxImages) {
      state = state.copyWith(
        error: 'Tối đa $adminPlaceMaxImages ảnh.',
      );
      return null;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final updated = await ref
          .read(adminPlacesRepositoryProvider)
          .updatePlace(
            placeId: placeId,
            description: description,
            images: images,
          );
      final results = state.results
          .map((p) => p.id == updated.id ? updated : p)
          .toList();
      state = state.copyWith(
        results: results,
        isSaving: false,
        lastUpdated: updated,
      );
      return updated;
    } catch (e) {
      state = state.copyWith(isSaving: false, error: _shortSaveError(e));
      return null;
    }
  }
}

final adminPlacesProvider =
    NotifierProvider<AdminPlacesNotifier, AdminPlacesState>(
      AdminPlacesNotifier.new,
    );
