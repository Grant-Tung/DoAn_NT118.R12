import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../data/review_repository.dart';

class PlaceReviewsState {
  const PlaceReviewsState({
    this.placeId = '',
    this.reviews = const [],
    this.isLoading = false,
    this.error,
    this.submitting = false,
  });

  final String placeId;
  final List<PlaceReview> reviews;
  final bool isLoading;
  final String? error;
  final bool submitting;

  PlaceReviewsState copyWith({
    String? placeId,
    List<PlaceReview>? reviews,
    bool? isLoading,
    String? error,
    bool? submitting,
  }) => PlaceReviewsState(
    placeId: placeId ?? this.placeId,
    reviews: reviews ?? this.reviews,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    submitting: submitting ?? this.submitting,
  );
}

class PlaceReviewsNotifier extends Notifier<PlaceReviewsState> {
  @override
  PlaceReviewsState build() => const PlaceReviewsState();

  Future<void> load(String placeId) async {
    state = state.copyWith(placeId: placeId, isLoading: true, error: null);
    try {
      final reviews = await ref
          .read(reviewRepositoryProvider)
          .getPlaceReviews(placeId);
      state = state.copyWith(reviews: reviews, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Không tải được đánh giá: $e');
    }
  }

  /// Kiểm tra đủ điều kiện review không. Server yêu cầu đã check-in
  /// hoặc đặt hoạt động trước. Nếu tự gọi eligibility mà lỗi mạng thì
  /// cho mở form (để server quyết định khi submit) thay vì chặn hẳn.
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async {
    try {
      return await ref
          .read(reviewRepositoryProvider)
          .checkEligibility(placeId);
    } catch (_) {
      return (eligible: true, reason: null);
    }
  }

  /// Gửi đánh giá. Ảnh (nếu có) được upload trước qua /files/upload.
  /// Trả về null khi thành công, thông báo lỗi khi thất bại.
  Future<String?> submit({
    required String placeId,
    required Map<String, int> scores,
    String? text,
    List<XFile> photos = const [],
  }) async {
    state = state.copyWith(submitting: true);
    try {
      final repo = ref.read(reviewRepositoryProvider);
      final urls = <String>[];
      for (final photo in photos) {
        final url = await repo.uploadPhoto(photo);
        if (url.isNotEmpty) urls.add(url);
      }
      final review = await repo.createReview(
        placeId: placeId,
        scores: scores,
        text: text,
        photoUrls: urls,
      );
      state = state.copyWith(
        reviews: [review, ...state.reviews],
        submitting: false,
      );
      return null;
    } catch (e) {
      state = state.copyWith(submitting: false);
      return 'Gửi đánh giá thất bại: $e';
    }
  }
}

final placeReviewsProvider =
    NotifierProvider<PlaceReviewsNotifier, PlaceReviewsState>(
      PlaceReviewsNotifier.new,
    );
