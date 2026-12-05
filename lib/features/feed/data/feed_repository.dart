import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/offline/offline_cache.dart';
import '../../../shared/widgets/app_images.dart';
import 'feed_models.dart';

abstract interface class FeedRepository {
  Future<List<FeedPost>> getForYouPosts();
  Future<List<TopActiveUser>> getTopActiveUsers();
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  });
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  );
  Future<bool> toggleSave(String postId, bool currentSaved);
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  );
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
  });
}

class MockFeedRepository implements FeedRepository {
  static const _img = 'assets/images/placeholders';

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [
      FeedPost(
        id: 'post_1',
        authorName: 'Nhu Ngoc Nguyen',
        authorHandle: '@nhungoc',
        title: 'Airdream Forest Station',
        placeName: 'Airdream Forest Station',
        address: '07 Trần Quang Diệu, Xuân Hương – Đà Lạt, Lâm Đồng, Vietnam',
        category: 'Đồ uống',
        createdAtLabel: '4 thg 12, 2026 16:41',
        caption: '',
        rating: 4.4,
        reviewCount: 130,
        foodScore: 5,
        priceScore: 5,
        spaceScore: 5,
        serviceScore: 0,
        likeCount: 3,
        comments: [],
        accentColor: Color(0xFF8B5CF6),
        images: ['$_img/forest.jpg', AppImages.mountainClouds],
        authorAvatar: AppImages.woman3,
      ),
      FeedPost(
        id: 'post_2',
        authorName: 'alexanartist',
        authorHandle: '@alexanartist',
        title: 'Lễ hội Đèn lồng Quốc tế Hội An 2026',
        placeName: 'Lễ hội Đèn lồng Quốc tế Hội An 2026',
        address: 'Quảng trường sông Hoài, Phường Hội An, Đà Nẵng',
        category: 'Tham quan',
        createdAtLabel: '4 thg 12, 2026 17:40',
        caption: '',
        rating: 0,
        reviewCount: 0,
        foodScore: 0,
        priceScore: 0,
        spaceScore: 0,
        serviceScore: 0,
        likeCount: 3,
        comments: [],
        accentColor: Color(0xFF22A06B),
        images: [AppImages.hoiAnLanterns, AppImages.hoiAnTown],
        authorAvatar: AppImages.man1,
      ),
      FeedPost(
        id: 'post_3',
        authorName: 'Maya',
        authorHandle: '@maya.food',
        title: 'Quán Bò Tơ Ông Minh',
        placeName: 'Quán Bò Tơ Ông Minh',
        address: '49 Lê Hồng Phong, Xuân Hương – Đà Lạt, Lâm Đồng, Vietnam',
        category: 'Nhà hàng',
        createdAtLabel: '4 thg 12, 2026 17:20',
        caption: 'Giá ổn so với chất lượng, thịt bò mềm mọng, nhân viên có hỗ trợ nướng giúp, có ghế ngồi cho bé, recommend mn thử món Bò tơ ông Minh nha',
        rating: 4.6,
        reviewCount: 2913,
        foodScore: 5,
        priceScore: 4,
        spaceScore: 4,
        serviceScore: 5,
        likeCount: 3,
        comments: [],
        accentColor: Color(0xFFE5484D),
        images: ['$_img/beef.jpg', AppImages.noodle],
        authorAvatar: AppImages.woman1,
      ),
      FeedPost(
        id: 'post_4',
        authorName: 'kimdidau',
        authorHandle: '@kimdidau',
        title: 'Huế 3N2D 2026',
        placeName: 'Huế',
        address: 'Huế',
        category: 'Chuyến đi',
        createdAtLabel: 'đã chia sẻ chuyến đi • 21/06/2026',
        caption: 'chuyến đi team building vui vẻ',
        rating: 0,
        reviewCount: 0,
        foodScore: 0,
        priceScore: 0,
        spaceScore: 0,
        serviceScore: 0,
        likeCount: 19,
        comments: [
          FeedComment(
            id: 'c_hue_1',
            authorName: 'Linsie',
            content: 'Lịch trình gọn và hợp lý quá!',
            createdAtLabel: '3 giờ trước',
            avatar: AppImages.woman4,
          ),
        ],
        accentColor: Color(0xFF10A3FE),
        images: [AppImages.hueTemple, AppImages.hueCitadel],
        authorAvatar: AppImages.woman2,
        isTripShare: true,
        tripId: 'trip_hue_2026',
        tripDays: 3,
        tripStops: 27,
        tripMembers: 12,
      ),
      FeedPost(
        id: 'post_5',
        authorName: 'Nghia0183',
        authorHandle: '@nghia0183',
        title: 'Quảng Trị',
        placeName: 'Quảng Trị',
        address: 'Quảng Trị',
        category: 'Chuyến đi',
        createdAtLabel: 'đã chia sẻ chuyến đi • 01/12/2026',
        caption: '',
        rating: 0,
        reviewCount: 0,
        foodScore: 0,
        priceScore: 0,
        spaceScore: 0,
        serviceScore: 0,
        likeCount: 0,
        comments: [],
        accentColor: Color(0xFF8B5CF6),
        images: [AppImages.daNangBeach],
        authorAvatar: AppImages.man2,
        isTripShare: true,
        tripId: 'trip_hue_2026',
        tripDays: 4,
        tripStops: 29,
        tripMembers: 1,
      ),
      FeedPost(
        id: 'post_6',
        authorName: 'Nhu Ngoc Nguyen',
        authorHandle: '@nhungoc',
        title: 'Lẩu Gà Ớt Hiểm ORIN',
        placeName: 'Lẩu Gà Ớt Hiểm ORIN',
        address: 'Phường Lâm Viên – Đà Lạt, Lâm Đồng',
        category: 'Nhà hàng',
        createdAtLabel: '4 thg 12, 2026 18:31',
        caption: '',
        rating: 0,
        reviewCount: 0,
        foodScore: 5,
        priceScore: 5,
        spaceScore: 5,
        serviceScore: 5,
        likeCount: 2,
        comments: [],
        accentColor: Color(0xFF8B5CF6),
        images: [AppImages.hotpot, AppImages.coffee],
        authorAvatar: AppImages.woman3,
      ),
      FeedPost(
        id: 'post_7',
        authorName: 'Matchaa',
        authorHandle: '@matchaa',
        title: 'Săn mây Sa Pa',
        placeName: 'Ruộng bậc thang Sa Pa',
        address: 'Sa Pa, Lào Cai, Vietnam',
        category: 'Tham quan',
        createdAtLabel: '3 thg 12, 2026 07:15',
        caption: 'Dậy từ 5h sáng leo lên đồi, mây trôi dưới chân, nắng lên là cả thung lũng vàng rực. Đáng!',
        rating: 4.9,
        reviewCount: 86,
        foodScore: 4,
        priceScore: 5,
        spaceScore: 5,
        serviceScore: 4,
        likeCount: 42,
        comments: [],
        accentColor: Color(0xFF22A06B),
        images: [AppImages.mountainClouds, AppImages.saPaTerraces],
        authorAvatar: AppImages.man3,
      ),
    ];
  }

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async => const [
    TopActiveUser(
      rank: 1,
      id: 'u_m',
      name: 'Matchaa',
      checkinCount: 31,
      avatarColor: Color(0xFFE5484D),
      avatar: AppImages.man3,
    ),
    TopActiveUser(
      rank: 2,
      id: 'u_l',
      name: 'Linsie',
      checkinCount: 6,
      avatarColor: Color(0xFF8B5CF6),
      avatar: AppImages.woman4,
    ),
    TopActiveUser(
      rank: 3,
      id: 'u_n',
      name: 'Nhu Ngoc Nguyen',
      checkinCount: 4,
      avatarColor: Color(0xFF22A06B),
      avatar: AppImages.woman3,
    ),
  ];

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async => FeedPost(
    id: 'post_${DateTime.now().millisecondsSinceEpoch}',
    authorName: authorName,
    authorHandle: '@${authorName.toLowerCase().replaceAll(' ', '')}',
    title: placeName,
    placeName: placeName,
    address: address,
    category: category,
    createdAtLabel: 'Vừa xong',
    caption: caption,
    rating: 5.0,
    reviewCount: 1,
    foodScore: 5,
    priceScore: 5,
    spaceScore: 5,
    serviceScore: 5,
    likeCount: 0,
    comments: const [],
    accentColor: const Color(0xFF10A3FE),
    images: const [AppImages.travelPlan],
  );

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) async {
    final next = !currentLiked;
    return (
      isLiked: next,
      likeCount: next ? currentCount + 1 : (currentCount - 1).clamp(0, 999999),
    );
  }

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) async =>
      !currentSaved;

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) async => FeedComment(
    id: 'c_${DateTime.now().millisecondsSinceEpoch}',
    authorName: authorName,
    content: content,
    createdAtLabel: 'Vừa xong',
  );

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
  }) async => hasPhoto ? 10 : 5;
}

class RemoteFeedRepository implements FeedRepository {
  RemoteFeedRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    // P1-10: lưu response để hiển thị lại khi mất mạng.
    List<dynamic> rawFeed;
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.feedForYou,
        queryParameters: const {'limit': 50},
      );
      rawFeed = res.data ?? const [];
      await OfflineCache.instance.put('feed:for_you', rawFeed);
    } on DioException catch (e) {
      if (!OfflineCache.isNetworkError(e)) rethrow;
      final cached = await OfflineCache.instance.get('feed:for_you');
      if (cached == null) rethrow;
      rawFeed = (cached as List?) ?? const [];
    }
    final userNames = <String, String>{};
    final placeNames = <String, String>{};
    try {
      final uRes = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.users,
        queryParameters: const {'limit': 100},
      );
      for (final raw in uRes.data ?? const []) {
        if (raw is Map<String, dynamic>) {
          final id = raw['id'] as String?;
          final name =
              (raw['displayName'] as String?) ??
              (raw['username'] as String?) ??
              '';
          if (id != null && id.isNotEmpty) userNames[id] = name;
        }
      }
    } catch (_) {}
    try {
      final pRes = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.places,
        queryParameters: const {'limit': 100},
      );
      for (final raw in pRes.data ?? const []) {
        if (raw is Map<String, dynamic>) {
          final id = raw['id'] as String?;
          final name = raw['name'] as String?;
          if (id != null && name != null) placeNames[id] = name;
        }
      }
    } catch (_) {}

    return rawFeed.map((raw) {
      final m = raw as Map<String, dynamic>;
      final uid = m['userId'] as String? ?? '';
      final pid = m['placeId'] as String? ?? '';
      final author =
          (m['authorName'] as String?) ?? userNames[uid] ?? 'Bạn đồng hành';
      final caption = (m['caption'] as String?) ?? (m['text'] as String?) ?? '';
      final placeTitle =
          (m['placeName'] as String?) ?? placeNames[pid] ?? 'Việt Nam';
      final photos = (m['photoUrls'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      return FeedPost(
        id: m['id'] as String? ?? '',
        authorName: author,
        authorHandle:
            (m['authorHandle'] as String?) ??
            '@${author.toLowerCase().replaceAll(' ', '')}',
        title: (m['title'] as String?) ?? placeTitle,
        placeName: placeTitle,
        address: (m['address'] as String?) ?? 'Việt Nam',
        category:
            (m['category'] as String?) ??
            (m['kind'] == 'checkin' ? 'Tham quan' : 'Chuyến đi'),
        createdAtLabel:
            (m['createdAtLabel'] as String?) ??
            ((m['createdAt'] as String?)?.split('T').first ?? 'Gần đây'),
        caption: caption,
        rating: (m['rating'] as num?)?.toDouble() ?? 4.7,
        reviewCount: (m['reviewCount'] as num?)?.toInt() ?? 1,
        foodScore: (m['foodScore'] as num?)?.toInt() ?? 5,
        priceScore: (m['priceScore'] as num?)?.toInt() ?? 5,
        spaceScore: (m['spaceScore'] as num?)?.toInt() ?? 5,
        serviceScore: (m['serviceScore'] as num?)?.toInt() ?? 5,
        likeCount: (m['likeCount'] as num?)?.toInt() ?? 0,
        comments: const [],
        accentColor: const Color(0xFF10A3FE),
        images: photos.isNotEmpty ? photos : const [AppImages.travelPlan],
      );
    }).toList();
  }

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.usersTopActive,
    );
    final raw = res.data ?? const [];
    return [
      for (var i = 0; i < raw.length; i++)
        TopActiveUser.fromJson({
          ...(raw[i] as Map<String, dynamic>),
          'rank': (raw[i] as Map<String, dynamic>)['rank'] ?? (i + 1),
          'name':
              (raw[i] as Map<String, dynamic>)['name'] ??
              (raw[i] as Map<String, dynamic>)['displayName'] ??
              (raw[i] as Map<String, dynamic>)['username'] ??
              'Bạn đồng hành',
        }),
    ];
  }

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.posts,
      data: {'text': caption.isNotEmpty ? '$placeName — $caption' : placeName},
    );
    final m = res.data ?? const {};
    return FeedPost(
      id: m['id'] as String? ?? 'post_${DateTime.now().millisecondsSinceEpoch}',
      authorName: authorName,
      authorHandle: '@${authorName.toLowerCase().replaceAll(' ', '')}',
      title: placeName,
      placeName: placeName,
      address: address,
      category: category,
      createdAtLabel: 'Vừa xong',
      caption: caption,
      rating: 5.0,
      reviewCount: 1,
      foodScore: 5,
      priceScore: 5,
      spaceScore: 5,
      serviceScore: 5,
      likeCount: 0,
      comments: const [],
      accentColor: const Color(0xFF10A3FE),
      images: const [AppImages.travelPlan],
    );
  }

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.posts}/$postId/like',
    );
    return (
      isLiked:
          (res.data?['liked'] as bool?) ??
          (res.data?['isLiked'] as bool?) ??
          !currentLiked,
      likeCount: (res.data?['likeCount'] as num?)?.toInt() ?? currentCount,
    );
  }

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.posts}/$postId/save',
    );
    return res.data?['isSaved'] as bool? ?? !currentSaved;
  }

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.contentComments,
      data: {'contentId': postId, 'contentType': 'post', 'text': content},
    );
    final m = res.data ?? const {};
    return FeedComment(
      id: m['id'] as String? ?? 'c_${DateTime.now().millisecondsSinceEpoch}',
      authorName: authorName,
      content: (m['text'] as String?) ?? content,
      createdAtLabel: 'Vừa xong',
    );
  }

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.checkins,
      data: {
        'placeId': 'hoan-kiem',
        'caption': caption.isEmpty ? placeName : caption,
        'photoSource': hasPhoto ? 'camera' : 'library',
        'locationVerified': true,
        'visibility': isPublic ? 'public' : 'private',
      },
    );
    return (res.data?['starsAwarded'] as num?)?.toInt() ?? 0;
  }
}

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  if (EnvConfig.useMock) return MockFeedRepository();
  return RemoteFeedRepository(ref.watch(dioClientProvider));
});
