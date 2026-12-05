import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../explore/data/explore_models.dart';
import '../data/admin_places_repository.dart';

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
        error: 'Không tìm được địa điểm: $e',
      );
    }
  }

  /// Lưu mô tả/ảnh đã sửa; trả về địa điểm mới (null khi lỗi).
  Future<PlaceSummary?> updatePlace({
    required String placeId,
    String? description,
    List<String>? images,
  }) async {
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
      state = state.copyWith(isSaving: false, error: 'Không lưu được: $e');
      return null;
    }
  }
}

final adminPlacesProvider =
    NotifierProvider<AdminPlacesNotifier, AdminPlacesState>(
      AdminPlacesNotifier.new,
    );
