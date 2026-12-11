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

  /// Điểm trung bình của các đánh giá đang hiển thị (mẫu + của mình),
  /// cập nhật ngay khi viết/xóa đánh giá. Chưa có đánh giá thì 0.
  double get averageScore {
    if (reviews.isEmpty) return 0;
    final sum = reviews.fold<int>(0, (a, r) => a + r.overallScore);
    return sum / reviews.length;
  }

  int get reviewCount => reviews.length;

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
      // Màn hình có thể đã chuyển sang địa điểm khác trong lúc chờ.
      if (state.placeId != placeId) return;
      state = state.copyWith(reviews: reviews, isLoading: false);
    } catch (e) {
      if (state.placeId != placeId) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được đánh giá: $e',
      );
    }
  }

  /// Kiểm tra đủ điều kiện review không. Demo offline luôn đủ điều kiện;
  /// bản server yêu cầu đã check-in hoặc đặt hoạt động trước. Nếu tự gọi
  /// eligibility mà lỗi mạng thì cho mở form (để server quyết định khi
  /// submit) thay vì chặn hẳn.
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async {
    try {
      return await ref.read(reviewRepositoryProvider).checkEligibility(placeId);
    } catch (_) {
      return (eligible: true, reason: null);
    }
  }

  /// Gửi đánh giá: lưu local ở `tp_v1_reviews` (demo) rồi hiện ngay đầu
  /// danh sách, đồng thời làm mới tab Đánh giá ở Profile.
  /// [photos] là ảnh chọn từ thư viện (copy vào `user_media/`),
  /// [samplePhotoPaths] là ảnh mẫu sẵn trong app (`assets/...`).
  /// Trả về null khi thành công, thông báo lỗi khi thất bại.
  Future<String?> submit({
    required String placeId,
    String placeName = '',
    required Map<String, int> scores,
    String? text,
    List<XFile> photos = const [],
    List<String> samplePhotoPaths = const [],
  }) async {
    state = state.copyWith(submitting: true);
    try {
      final repo = ref.read(reviewRepositoryProvider);
      final urls = <String>[...samplePhotoPaths];
      for (final photo in photos) {
        final url = await repo.uploadPhoto(photo);
        if (url.isNotEmpty) urls.add(url);
      }
      final review = await repo.createReview(
        placeId: placeId,
        placeName: placeName,
        scores: scores,
        text: text,
        photoUrls: urls.take(3).toList(),
      );
      state = state.copyWith(
        reviews: [review, ...state.reviews],
        submitting: false,
      );
      ref.invalidate(myReviewsProvider);
      return null;
    } catch (e) {
      state = state.copyWith(submitting: false);
      return 'Gửi đánh giá thất bại: $e';
    }
  }

  /// Xóa đánh giá của mình: gỡ khỏi danh sách đang hiện, khỏi kho local
  /// và khỏi tab Đánh giá ở Profile. Trả về null khi thành công.
  Future<String?> deleteReview(String reviewId) async {
    try {
      await ref.read(reviewRepositoryProvider).deleteReview(reviewId);
      state = state.copyWith(
        reviews: state.reviews.where((r) => r.id != reviewId).toList(),
      );
      ref.invalidate(myReviewsProvider);
      return null;
    } catch (e) {
      return 'Xóa đánh giá thất bại: $e';
    }
  }
}

final placeReviewsProvider =
    NotifierProvider<PlaceReviewsNotifier, PlaceReviewsState>(
      PlaceReviewsNotifier.new,
    );

/// Đánh giá địa điểm do chính mình viết (mới nhất trước) cho tab Đánh giá
/// ở Profile. Đọc từ `tp_v1_reviews` nên mở lại app vẫn còn; viết/xóa
/// đánh giá xong provider này được invalidate để hiện ngay.
final myReviewsProvider = FutureProvider<List<PlaceReview>>((ref) {
  return ref.watch(reviewRepositoryProvider).getMyReviews();
});
