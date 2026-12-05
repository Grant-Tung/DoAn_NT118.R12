import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_images.dart';

/// Đánh giá địa điểm — khớp ReviewOut (schemas_feed_checkins.py).
/// Backend không trả tên tác giả nên hiển thị "Bạn đồng hành" khi không rõ.
/// Mọi shape backend đều là SUY LUẬN nên fromJson chịu được field thiếu/null.
class PlaceReview {
  const PlaceReview({
    required this.id,
    this.userId = '',
    this.authorName = 'Bạn đồng hành',
    this.scores = const {},
    this.text = '',
    this.photoUrls = const [],
    this.helpfulCount = 0,
    this.createdAt,
  });

  factory PlaceReview.fromJson(Map<String, dynamic> json) {
    final scores = <String, int>{};
    final rawScores = json['scores'];
    if (rawScores is Map) {
      for (final e in rawScores.entries) {
        final v = e.value;
        if (v is num) scores[e.key.toString()] = v.toInt();
      }
    }
    return PlaceReview(
      id: (json['id'] as Object?)?.toString() ?? '',
      userId: (json['userId'] as Object?)?.toString() ?? '',
      authorName: (json['authorName'] as String?) ?? 'Bạn đồng hành',
      scores: scores,
      text: (json['text'] as String?) ?? '',
      photoUrls: (json['photoUrls'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      helpfulCount: (json['helpfulCount'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] as String?,
    );
  }

  final String id;
  final String userId;
  final String authorName;
  final Map<String, int> scores;
  final String text;
  final List<String> photoUrls;
  final int helpfulCount;
  final String? createdAt;

  int get overallScore {
    if (scores.isEmpty) return 0;
    final sum = scores.values.fold<int>(0, (a, b) => a + b);
    return (sum / scores.length).round().clamp(0, 5);
  }

  String get timeLabel {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    final parts = raw.split('T');
    if (parts.length == 2) return '${parts[0]} ${parts[1].substring(0, 5)}';
    return parts.first;
  }
}

abstract interface class ReviewRepository {
  Future<List<PlaceReview>> getPlaceReviews(String placeId);
  Future<PlaceReview> createReview({
    required String placeId,
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    // 'place' (mặc định) hoặc 'activity' — khớp ReviewCreate.targetType
    // của backend (đánh giá sau khi dùng cho booking hoạt động).
    String targetType = 'place',
  });
  Future<({bool eligible, String? reason})> checkEligibility(String placeId);
  Future<String> uploadPhoto(XFile file);

  /// §7.2: feed đánh giá mới nhất (`GET /reviews/feed`).
  /// `reviews/eligibility` ĐÃ nối sẵn từ P0-6 (checkEligibility trên).
  Future<List<PlaceReview>> getReviewFeed({int limit = 20});
}

class MockReviewRepository implements ReviewRepository {
  final List<PlaceReview> _reviews = [
    const PlaceReview(
      id: 'r_mock_1',
      authorName: 'quyen nguyen',
      scores: {'space': 5, 'food': 5, 'price': 4, 'service': 5},
      text: 'Ngỡ như mùa Thu Hà Nội về lần nữa',
      photoUrls: [AppImages.hanoiLake, AppImages.hanoiOld],
      helpfulCount: 5,
      createdAt: '2026-12-03T20:42:00',
    ),
    const PlaceReview(
      id: 'r_mock_2',
      authorName: 'kimdidau',
      scores: {'space': 5, 'food': 4, 'price': 5, 'service': 4},
      text: 'Hồ Gươm mùa thu bây giờ mới đến sao',
      photoUrls: [AppImages.hanoiOld],
      helpfulCount: 2,
      createdAt: '2026-12-03T17:20:00',
    ),
  ];

  @override
  Future<List<PlaceReview>> getPlaceReviews(String placeId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_reviews);
  }

  @override
  Future<PlaceReview> createReview({
    required String placeId,
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    String targetType = 'place',
  }) async {
    final review = PlaceReview(
      id: 'r_${DateTime.now().millisecondsSinceEpoch}',
      authorName: 'Bạn',
      scores: scores,
      text: text ?? '',
      photoUrls: photoUrls,
      createdAt: DateTime.now().toIso8601String(),
    );
    _reviews.insert(0, review);
    return review;
  }

  @override
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async => (eligible: true, reason: null);

  @override
  Future<String> uploadPhoto(XFile file) async => file.path;

  @override
  Future<List<PlaceReview>> getReviewFeed({int limit = 20}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_reviews.take(limit));
  }
}

class RemoteReviewRepository implements ReviewRepository {
  RemoteReviewRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceReview>> getPlaceReviews(String placeId) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      '${ApiConfig.reviews}/places/$placeId',
      queryParameters: const {'limit': 20},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PlaceReview.fromJson)
        .toList();
  }

  @override
  Future<PlaceReview> createReview({
    required String placeId,
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    String targetType = 'place',
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.reviews,
      data: {
        'targetType': targetType,
        'targetId': placeId,
        'scores': scores,
        'text': text ?? '',
        'photos': photoUrls,
      },
    );
    return PlaceReview.fromJson(res.data ?? const {});
  }

  @override
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.reviewsEligibility,
      queryParameters: {'targetId': placeId, 'targetType': 'place'},
    );
    final m = res.data ?? const {};
    return (
      eligible: m['eligible'] as bool? ?? false,
      reason: m['reason'] as String?,
    );
  }

  @override
  Future<String> uploadPhoto(XFile file) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.name.isNotEmpty ? file.name : 'photo.jpg',
        contentType: uploadContentType(file.name.isNotEmpty ? file.name : 'photo.jpg'),
      ),
    });
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.filesUpload,
      data: form,
    );
    return (res.data?['url'] as String?) ?? '';
  }

  @override
  Future<List<PlaceReview>> getReviewFeed({int limit = 20}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.reviewsFeed,
      queryParameters: {'limit': limit},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PlaceReview.fromJson)
        .toList();
  }
}

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  if (EnvConfig.useMock) return MockReviewRepository();
  return RemoteReviewRepository(ref.watch(dioClientProvider));
});
