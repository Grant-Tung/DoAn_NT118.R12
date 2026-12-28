import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_images.dart';
import 'mock_catalog.dart';

/// Tài khoản demo viết đánh giá trong app offline.
const String kDemoReviewerName = 'Công Tùng';
const String kDemoReviewerHandle = '@congtung.di';
const String kDemoReviewerAvatar = AppImages.profileCongTung;

/// Đánh giá địa điểm.
///
/// Bản demo offline lưu đánh giá của mình vào SharedPreferences qua
/// [LocalDemoStore] (key `tp_v1_reviews`): JSON chỉ giữ đường dẫn ảnh
/// tương đối (`assets/...` cho ảnh mẫu, `user_media/...` cho ảnh chọn từ
/// thư viện). Đánh giá mẫu (id `seed_...`) nằm sẵn trong code.
/// [fromJson] chịu được field thiếu/null và cả dạng server trả về.
class PlaceReview {
  const PlaceReview({
    required this.id,
    this.placeId = '',
    this.placeName = '',
    this.targetType = 'place',
    this.userId = '',
    this.authorName = 'Bạn đồng hành',
    this.authorHandle = '',
    this.avatarPath = '',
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
    // Dạng rút gọn (chỉ có sao tổng) vẫn đọc được.
    final stars = json['stars'] ?? json['rating'];
    if (scores.isEmpty && stars is num) {
      scores['overall'] = stars.toInt().clamp(1, 5);
    }
    final rawPhotos = json['photoUrls'] ?? json['photos'] ?? json['images'];
    return PlaceReview(
      id: (json['id'] as Object?)?.toString() ?? '',
      placeId:
          (json['placeId'] as Object?)?.toString() ??
          (json['targetId'] as Object?)?.toString() ??
          '',
      placeName: (json['placeName'] as String?) ?? '',
      targetType: (json['targetType'] as String?) ?? 'place',
      userId: (json['userId'] as Object?)?.toString() ?? '',
      authorName: (json['authorName'] as String?) ?? 'Bạn đồng hành',
      authorHandle: (json['authorHandle'] as String?) ?? '',
      avatarPath: (json['avatarPath'] as String?) ?? '',
      scores: scores,
      text: (json['text'] as String?) ?? (json['content'] as String?) ?? '',
      photoUrls: rawPhotos is List
          ? rawPhotos.map((e) => e.toString()).toList()
          : const [],
      helpfulCount: (json['helpfulCount'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] as String?,
    );
  }

  final String id;
  final String placeId;
  final String placeName;

  /// 'place' (đánh giá địa điểm) hoặc 'activity' (sau khi đặt hoạt động).
  final String targetType;
  final String userId;
  final String authorName;
  final String authorHandle;
  final String avatarPath;
  final Map<String, int> scores;
  final String text;
  final List<String> photoUrls;
  final int helpfulCount;
  final String? createdAt;

  /// Đánh giá do chính mình viết trong app (xóa được).
  bool get isMine => id.startsWith('usr_');

  /// Sao tổng 0–5: ưu tiên 'overall', không có thì trung bình các khía cạnh.
  int get overallScore {
    final overall = scores['overall'];
    if (overall != null) return overall.clamp(0, 5);
    if (scores.isEmpty) return 0;
    final sum = scores.values.fold<int>(0, (a, b) => a + b);
    return (sum / scores.length).round().clamp(0, 5);
  }

  String get timeLabel {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      final diff = DateTime.now().difference(parsed);
      if (diff.inMinutes < 2) return 'Vừa xong';
      if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
      if (diff.inDays < 1) return '${diff.inHours} giờ trước';
      if (diff.inDays < 30) return '${diff.inDays} ngày trước';
    }
    final parts = raw.split('T');
    if (parts.length == 2 && parts[1].length >= 5) {
      return '${parts[0]} ${parts[1].substring(0, 5)}';
    }
    return parts.first;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'placeId': placeId,
    'placeName': placeName,
    'targetType': targetType,
    'userId': userId,
    'authorName': authorName,
    'authorHandle': authorHandle,
    'avatarPath': avatarPath,
    'scores': scores,
    'stars': overallScore,
    'text': text,
    'photoUrls': photoUrls,
    'helpfulCount': helpfulCount,
    'createdAt': createdAt,
  };
}

abstract interface class ReviewRepository {
  Future<List<PlaceReview>> getPlaceReviews(String placeId);

  /// Đánh giá địa điểm do chính mình viết, mới nhất trước (tab Đánh giá
  /// ở Profile).
  Future<List<PlaceReview>> getMyReviews();

  Future<PlaceReview> createReview({
    required String placeId,
    String placeName = '',
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    // 'place' (mặc định) hoặc 'activity' — khớp ReviewCreate.targetType
    // của backend (đánh giá sau khi dùng cho booking hoạt động).
    String targetType = 'place',
  });

  /// Xóa đánh giá của mình theo id.
  Future<void> deleteReview(String reviewId);

  Future<({bool eligible, String? reason})> checkEligibility(String placeId);
  Future<String> uploadPhoto(XFile file);

  /// Feed đánh giá mới nhất (`GET /reviews/feed` ở bản server).
  Future<List<PlaceReview>> getReviewFeed({int limit = 20});
}

/// Đánh giá mẫu của người khác, xoay theo địa điểm để mỗi nơi một bộ
/// khác nhau nhưng ổn định giữa các lần mở app.
class _SeedReview {
  const _SeedReview(
    this.authorName,
    this.avatarPath,
    this.scores,
    this.text,
    this.photoUrls,
    this.helpfulCount,
    this.createdAt,
  );

  final String authorName;
  final String avatarPath;
  final Map<String, int> scores;
  final String text;
  final List<String> photoUrls;
  final int helpfulCount;
  final String createdAt;
}

const _seedPool = <_SeedReview>[
  _SeedReview(
    'quyen nguyen',
    AppImages.woman4,
    {'space': 5, 'food': 5, 'price': 4, 'service': 5},
    'Ngỡ như mùa Thu Hà Nội về lần nữa, đi buổi sáng sớm là đẹp nhất.',
    [AppImages.hanoiLake, AppImages.hanoiOld],
    5,
    '2026-12-03T20:42:00',
  ),
  _SeedReview(
    'kimdidau',
    AppImages.woman2,
    {'space': 4, 'food': 4, 'price': 5, 'service': 4},
    'Không gian thoáng, nhân viên thân thiện, giá hợp lý so với khu vực.',
    [AppImages.hanoiOld],
    2,
    '2026-12-01T17:20:00',
  ),
  _SeedReview(
    'minhanh.travel',
    AppImages.woman1,
    {'space': 5, 'food': 4, 'price': 4, 'service': 5},
    'Chụp ảnh góc nào cũng đẹp, nên đến trước 9h để tránh đông.',
    [AppImages.hoiAnLanterns],
    8,
    '2026-11-28T09:15:00',
  ),
  _SeedReview(
    'ducanh.pham',
    AppImages.man1,
    {'space': 4, 'food': 5, 'price': 3, 'service': 4},
    'Trải nghiệm đáng tiền, trừ điểm gửi xe hơi xa một chút.',
    [AppImages.hueCitadel],
    3,
    '2026-11-25T14:30:00',
  ),
  _SeedReview(
    'linhchi_99',
    AppImages.woman3,
    {'space': 5, 'food': 5, 'price': 5, 'service': 5},
    'Đi cùng gia đình rất hợp, trẻ con cũng thích. Sẽ quay lại!',
    [AppImages.daNangBeach],
    11,
    '2026-11-20T18:05:00',
  ),
  _SeedReview(
    'tuan.vu',
    AppImages.man2,
    {'space': 3, 'food': 4, 'price': 4, 'service': 3},
    'Ổn nhưng cuối tuần khá đông, nên đặt trước nếu đi nhóm đông.',
    [],
    1,
    '2026-11-15T11:40:00',
  ),
];

/// 3 đánh giá mẫu cho [placeId] (id `seed_review_<placeId>_<i>`).
List<PlaceReview> seedReviewsForPlace(String placeId, {String placeName = ''}) {
  final place = MockCatalog.placeById(placeId);
  final resolvedPlaceName = placeName.isNotEmpty
      ? placeName
      : (place?.originalName ?? place?.name ?? '');
  final offset =
      placeId.codeUnits.fold<int>(0, (a, b) => a + b) % _seedPool.length;
  return [
    for (var i = 0; i < 3; i++)
      () {
        final seed = _seedPool[(offset + i) % _seedPool.length];
        return PlaceReview(
          id: 'seed_review_${placeId}_$i',
          placeId: placeId,
          placeName: resolvedPlaceName,
          authorName: seed.authorName,
          avatarPath: seed.avatarPath,
          scores: seed.scores,
          text: seed.text,
          photoUrls: seed.photoUrls,
          helpfulCount: seed.helpfulCount,
          createdAt: seed.createdAt,
        );
      }(),
  ];
}

int _byNewest(PlaceReview a, PlaceReview b) =>
    (b.createdAt ?? '').compareTo(a.createdAt ?? '');

/// Repository demo offline: đánh giá mẫu trong code + đánh giá của mình
/// lưu ở `tp_v1_reviews`, đọc lại sau khi mở lại app vẫn còn.
class MockReviewRepository implements ReviewRepository {
  MockReviewRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  @override
  Future<List<PlaceReview>> getPlaceReviews(String placeId) async {
    final seeds = seedReviewsForPlace(placeId);
    final merged = await _store.merged(
      LocalDemoStore.reviewsKey,
      seeds.map((r) => r.toJson()).toList(),
    );
    final reviews =
        merged
            .map(PlaceReview.fromJson)
            .where((r) => r.placeId == placeId && r.targetType == 'place')
            .toList()
          ..sort(_byNewest);
    return reviews;
  }

  @override
  Future<List<PlaceReview>> getMyReviews() async {
    final items = await _store.readList(LocalDemoStore.reviewsKey);
    final mine =
        items
            .map(PlaceReview.fromJson)
            .where((r) => r.isMine && r.targetType == 'place')
            .toList()
          ..sort(_byNewest);
    return mine;
  }

  @override
  Future<PlaceReview> createReview({
    required String placeId,
    String placeName = '',
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    String targetType = 'place',
  }) async {
    final review = PlaceReview(
      id: LocalDemoStore.newUserId(),
      placeId: placeId,
      placeName: placeName,
      targetType: targetType,
      authorName: kDemoReviewerName,
      authorHandle: kDemoReviewerHandle,
      avatarPath: kDemoReviewerAvatar,
      scores: scores,
      text: text ?? '',
      photoUrls: photoUrls,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _store.upsert(LocalDemoStore.reviewsKey, review.toJson());
    return review;
  }

  @override
  Future<void> deleteReview(String reviewId) =>
      _store.removeById(LocalDemoStore.reviewsKey, reviewId);

  /// Demo offline: ai cũng viết đánh giá được, không cần check-in trước.
  @override
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async => (eligible: true, reason: null);

  /// Ảnh từ thư viện: copy vào `user_media/`, trả đường dẫn tương đối để
  /// lưu JSON. Không copy được (vd thiếu plugin) thì giữ đường dẫn gốc.
  @override
  Future<String> uploadPhoto(XFile file) async {
    try {
      return await _store.saveLocalMedia(file);
    } catch (_) {
      return file.path;
    }
  }

  @override
  Future<List<PlaceReview>> getReviewFeed({int limit = 20}) async {
    final mine = await getMyReviews();
    // Một đánh giá mẫu cho mỗi địa điểm ở cả 3 thành phố chính để Feed
    // trộn được với bài đăng mà không dồn nhiều nhận xét cùng một nơi.
    const feedPlaceIds = [
      'p_hanoi_1',
      'p_hue_1',
      'p_dalat_3',
      'p_hanoi_5',
      'p_hue_2',
      'p_dalat_4',
      'p_hanoi_8',
      'p_hue_7',
    ];
    final seeds = <PlaceReview>[
      for (var i = 0; i < feedPlaceIds.length; i++)
        seedReviewsForPlace(feedPlaceIds[i])[i % 3],
    ];
    final seen = <String>{};
    final all = [
      for (final review in [...mine, ...seeds])
        if (seen.add(review.id)) review,
    ]..sort(_byNewest);
    return all.take(limit).toList();
  }
}

class RemoteReviewRepository implements ReviewRepository {
  RemoteReviewRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceReview>> getPlaceReviews(String placeId) async {
    final res = await _dioClient.dio.get<dynamic>(
      '${ApiConfig.reviews}/places/$placeId',
      queryParameters: const {'limit': 20},
    );
    final raw = res.data;
    final list = raw is List
        ? raw
        : (raw is Map ? raw['items'] as List? : null) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(PlaceReview.fromJson)
        .toList();
  }

  /// Server chưa có endpoint "đánh giá của tôi" riêng — không bịa thêm,
  /// tab Đánh giá khi đó chỉ hiện dữ liệu mẫu.
  @override
  Future<List<PlaceReview>> getMyReviews() async => const [];

  @override
  Future<PlaceReview> createReview({
    required String placeId,
    String placeName = '',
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

  /// Server chưa có endpoint xóa đánh giá — báo lỗi rõ thay vì giả vờ xóa.
  @override
  Future<void> deleteReview(String reviewId) =>
      throw UnsupportedError('Xóa đánh giá chỉ khả dụng với dữ liệu local');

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
        contentType: uploadContentType(
          file.name.isNotEmpty ? file.name : 'photo.jpg',
        ),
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
    final res = await _dioClient.dio.get<dynamic>(
      ApiConfig.reviewsFeed,
      queryParameters: {'limit': limit},
    );
    final raw = res.data;
    final list = raw is List
        ? raw
        : (raw is Map ? raw['items'] as List? : null) ?? const [];
    final remote = list
        .whereType<Map<String, dynamic>>()
        .map(PlaceReview.fromJson)
        .toList();
    if (remote.isEmpty) {
      return MockReviewRepository().getReviewFeed(limit: limit);
    }
    return remote;
  }
}

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  if (EnvConfig.useMock) return MockReviewRepository();
  return RemoteReviewRepository(ref.watch(dioClientProvider));
});
