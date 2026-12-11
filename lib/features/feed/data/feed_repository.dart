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
    // Id địa điểm thật (server kiểm tra tồn tại). Null = fallback
    // 'hoan-kiem' như trước (màn check-in cũ không truyền id).
    String? placeId,
    // Đã xác thực vị trí bằng GPS (đứng trong 500m quanh địa điểm) hay
    // chưa — màn check-in đo thật rồi truyền vào; KHÔNG được hardcode
    // true (trước đây Remote luôn gửi true dù chưa đo gì).
    bool locationVerified = false,
  });

  /// sự kiện trong feed (`GET /feed/events`) — backend trả các sự
  /// kiện sắp tới từ bảng events (tối đa 10, xếp theo giờ bắt đầu).
  Future<List<FeedEvent>> getFeedEvents();

  /// phản hồi về 1 nội dung feed (`POST /feed/feedback`).
  /// action: 'hide' | 'hide_author' | 'not_interested'.
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  });

  /// ghi nhận đã xem các nội dung (`POST /feed/impressions`).
  /// Server chỉ log số lượng, không lưu chi tiết từng contentId.
  Future<void> recordImpressions(List<String> contentIds);
}

/// Map 1 item `/feed/for-your` (shape thật `FeedItemOut`, đã kiểm chứng
/// bằng response thật thành [FeedPost] để hiển thị.
///
/// Shape thật chỉ có: `kind`, `id`, `userId`, `text`/`caption`,
/// `photoUrls`, `placeId`, `createdAt` — KHÔNG có `placeName`, `rating`,
/// `tripId`. Vì vậy:
/// - Tên địa điểm: tra `placeNames[placeId]`; nếu không có place (post
/// #1 "Airdream Forest Station" có `placeId: null`) thì dùng chính
/// `text` của bài làm tên — KHÔNG fallback `'Việt Nam'`.
/// - Rating: server không trả thì để 0 (UI ẩn sao) thay vì bịa 4.7.
/// - Trip share: đọc `tripId`/`trip_id`/object `trip` khi backend trả
/// thêm (field additive, chưa có ở response hiện tại thì giữ hành vi
/// cũ, không crash).
/// - Ảnh: `photoUrls: []` thì xoay vòng 1 ảnh có sẵn theo id bài
/// ([rotatingPhotoFor]) thay vì mọi bài chung 1 ảnh `travelPlan`.
FeedPost remoteFeedItemToPost(
  Map<String, dynamic> m,
  Map<String, String> userNames,
  Map<String, String> placeNames,
) {
  final uid = m['userId'] as String? ?? '';
  final pid = m['placeId'] as String? ?? '';
  final author =
      (m['authorName'] as String?) ?? userNames[uid] ?? 'Bạn đồng hành';
  final text = (m['text'] as String?) ?? '';
  final caption = (m['caption'] as String?) ?? text;
  final firstLine = text.split('\n').first.trim();
  // Không có địa điểm thật: dùng text làm tên hiển thị, lấy phần trước
  // ' — ' (vd: 'Huế 3N2D — 12 người,...' → 'Huế 3N2D') cho gọn.
  final textTitle = firstLine.split(' — ').first.trim();
  final placeTitle =
      (m['placeName'] as String?) ??
      (pid.isNotEmpty ? placeNames[pid] : null) ??
      (textTitle.isNotEmpty
          ? (textTitle.length > 80
                ? '${textTitle.substring(0, 80)}…'
                : textTitle)
          : 'Bài đăng');
  // Thông tin trip (additive — xem FeedPost.fromJson): khi backend trả
  // thêm thì render Ticket card, chưa có thì giữ dạng bài thường.
  final trip = m['trip'] is Map
      ? Map<String, dynamic>.from(m['trip'] as Map)
      : const <String, dynamic>{};
  final tripId =
      (m['tripId'] as Object?)?.toString() ??
      (m['trip_id'] as Object?)?.toString() ??
      (trip['id'] as Object?)?.toString();
  final isTripShare = tripId != null && tripId.isNotEmpty;
  final tripTitle = (trip['title'] as String?) ?? textTitle;
  final title =
      (m['title'] as String?) ??
      (isTripShare
          ? (tripTitle.isNotEmpty ? tripTitle : placeTitle)
          : placeTitle);
  final photos = (m['photoUrls'] as List<dynamic>? ?? const [])
      .map((e) => e.toString())
      .where((e) => e.isNotEmpty)
      .toList();
  final id = m['id'] as String? ?? '';
  // Ảnh bìa trip do backend trả kèm (`trip.coverImage` — ảnh điểm đến
  // đầu tiên có ảnh): dùng làm thumb Ticket card thay vì ảnh xoay vòng.
  final tripCover = (trip['coverImage'] as String?) ?? '';
  final images = photos.isNotEmpty
      ? photos
      : (tripCover.isNotEmpty ? [tripCover] : [rotatingPhotoFor(id)]);
  return FeedPost(
    id: id,
    authorName: author,
    authorHandle:
        (m['authorHandle'] as String?) ??
        '@${author.toLowerCase().replaceAll(' ', '')}',
    title: title,
    placeName: placeTitle,
    // Không có địa điểm thật thì để trống thay vì bịa 'Việt Nam'.
    address: (m['address'] as String?) ?? '',
    category:
        (m['category'] as String?) ??
        (isTripShare
            ? 'Chuyến đi'
            : (m['kind'] == 'checkin' ? 'Tham quan' : 'Chuyến đi')),
    createdAtLabel:
        (m['createdAtLabel'] as String?) ??
        ((m['createdAt'] as String?)?.split('T').first ?? 'Gần đây'),
    caption: caption,
    // Server không trả rating/review/scores: để 0 để UI ẩn đi,
    // không bịa 4.7 / 5 sao như trước.
    rating: (m['rating'] as num?)?.toDouble() ?? 0,
    reviewCount: (m['reviewCount'] as num?)?.toInt() ?? 0,
    foodScore: (m['foodScore'] as num?)?.toInt() ?? 0,
    priceScore: (m['priceScore'] as num?)?.toInt() ?? 0,
    spaceScore: (m['spaceScore'] as num?)?.toInt() ?? 0,
    serviceScore: (m['serviceScore'] as num?)?.toInt() ?? 0,
    likeCount: (m['likeCount'] as num?)?.toInt() ?? 0,
    comments: const [],
    accentColor: const Color(0xFF10A3FE),
    images: images,
    isTripShare: isTripShare,
    tripId: tripId,
    tripDays:
        (m['tripDays'] as num?)?.toInt() ??
        (trip['days'] as num?)?.toInt() ??
        (trip['dayCount'] as num?)?.toInt(),
    tripStops:
        (m['tripStops'] as num?)?.toInt() ??
        (trip['stops'] as num?)?.toInt() ??
        (trip['stopCount'] as num?)?.toInt(),
    tripMembers:
        (m['tripMembers'] as num?)?.toInt() ??
        (trip['members'] as num?)?.toInt() ??
        (trip['memberCount'] as num?)?.toInt(),
  );
}

class MockFeedRepository implements FeedRepository {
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
        images: [AppImages.camping, AppImages.mountainClouds],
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
        images: [AppImages.hotpot, AppImages.noodle],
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
        tripId: 'trip_quangtri_2026',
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
      // Bài mock bổ sung: demo chạy bằng mock phải
      // đủ bài để lướt (tổng 12 bài, đủ 4 chip lọc). Tác giả/avatar tái
      // dùng người đã có trong mock để không mâu thuẫn ảnh đại diện;
      // ảnh chọn đúng ngữ nghĩa theo AppImages, không bịa ảnh mới.
      FeedPost(
        id: 'post_8',
        authorName: 'Maya',
        authorHandle: '@maya.food',
        title: 'Bún chả Hương Liên',
        placeName: 'Bún chả Hương Liên',
        address: '24 Lê Văn Hưu, Hai Bà Trưng, Hà Nội',
        category: 'Nhà hàng',
        createdAtLabel: '5 thg 12, 2026 12:05',
        caption: 'Bún chả chuẩn vị Hà Nội, chả nướng thơm, nước chấm vừa miệng. Quán đông giờ trưa nên đi sớm một chút.',
        rating: 4.7,
        reviewCount: 1854,
        foodScore: 5,
        priceScore: 4,
        spaceScore: 4,
        serviceScore: 5,
        likeCount: 27,
        comments: [
          FeedComment(
            id: 'c_buncha_1',
            authorName: 'Linsie',
            content: 'Nhìn chả nướng là thèm rồi, cuối tuần phải ghé thử!',
            createdAtLabel: '2 giờ trước',
            avatar: AppImages.woman4,
          ),
        ],
        accentColor: Color(0xFFE5484D),
        images: [AppImages.bunCha, AppImages.pho],
        authorAvatar: AppImages.woman1,
      ),
      FeedPost(
        id: 'post_9',
        authorName: 'Nhu Ngoc Nguyen',
        authorHandle: '@nhungoc',
        title: 'Cà phê trứng Giảng',
        placeName: 'Cà phê trứng Giảng',
        address: '39 Nguyễn Hữu Huân, Hoàn Kiếm, Hà Nội',
        category: 'Đồ uống',
        createdAtLabel: '5 thg 12, 2026 09:20',
        caption: 'Cà phê trứng béo ngậy, ngồi tầng 2 nhìn xuống phố cổ buổi sáng, yên và chill.',
        rating: 4.8,
        reviewCount: 942,
        foodScore: 5,
        priceScore: 4,
        spaceScore: 5,
        serviceScore: 4,
        likeCount: 35,
        comments: [],
        accentColor: Color(0xFF8B5CF6),
        images: [AppImages.coffee, AppImages.hanoiOld],
        authorAvatar: AppImages.woman3,
      ),
      FeedPost(
        id: 'post_10',
        authorName: 'Matchaa',
        authorHandle: '@matchaa',
        title: 'Đà Lạt 2N1Đ săn mây',
        placeName: 'Đà Lạt',
        address: 'Đà Lạt, Lâm Đồng',
        category: 'Chuyến đi',
        createdAtLabel: 'đã chia sẻ chuyến đi • 05/12/2026',
        caption: '2 ngày 1 đêm: săn mây đồi chè, cắm trại ngắm bình minh, tối dạo chợ đêm.',
        rating: 0,
        reviewCount: 0,
        foodScore: 0,
        priceScore: 0,
        spaceScore: 0,
        serviceScore: 0,
        likeCount: 58,
        comments: [
          FeedComment(
            id: 'c_dalat_1',
            authorName: 'Nhu Ngoc Nguyen',
            content: 'Đồi chè buổi sáng đẹp quá, cho mình xin lịch trình chi tiết với!',
            createdAtLabel: '5 giờ trước',
            avatar: AppImages.woman3,
          ),
        ],
        accentColor: Color(0xFF22A06B),
        images: [AppImages.mountainClouds, AppImages.camping],
        authorAvatar: AppImages.man3,
        isTripShare: true,
        tripId: 'trip_dalat_2026',
        tripDays: 2,
        tripStops: 14,
        tripMembers: 4,
      ),
      FeedPost(
        id: 'post_11',
        authorName: 'kimdidau',
        authorHandle: '@kimdidau',
        title: 'Chùa Thiên Mụ lúc hoàng hôn',
        placeName: 'Chùa Thiên Mụ',
        address: 'Hương Long, Huế',
        category: 'Tham quan',
        createdAtLabel: '4 thg 12, 2026 17:50',
        caption: 'Hoàng hôn xuống sông Hương, tháp Phước Duyên lên đèn — khoảnh khắc đẹp nhất trong ngày ở Huế.',
        rating: 4.9,
        reviewCount: 210,
        foodScore: 4,
        priceScore: 5,
        spaceScore: 5,
        serviceScore: 4,
        likeCount: 23,
        comments: [],
        accentColor: Color(0xFF10A3FE),
        images: [AppImages.hueTemple, AppImages.hueCitadel],
        authorAvatar: AppImages.woman2,
      ),
      // Thẻ chuyến Hà Nội đặt cuối danh sách để xen kẽ với bài thường,
      // không dồn liền các thẻ chuyến Đà Lạt/Quảng Trị/Huế ở trên.
      FeedPost(
        id: 'post_12',
        authorName: 'Maya',
        authorHandle: '@maya.food',
        title: 'Hà Nội Foodtour 2N1Đ',
        placeName: 'Hà Nội',
        address: 'Phố cổ, Hoàn Kiếm, Hà Nội',
        category: 'Chuyến đi',
        createdAtLabel: 'đã chia sẻ chuyến đi • 06/12/2026',
        caption: '2 ngày ăn sập phố cổ: sáng phở, trưa bún chả, chiều cà phê trứng, tối lượn chợ đêm ăn vặt. No căng mà vẫn muốn quay lại!',
        rating: 0,
        reviewCount: 0,
        foodScore: 0,
        priceScore: 0,
        spaceScore: 0,
        serviceScore: 0,
        likeCount: 41,
        comments: [
          FeedComment(
            id: 'c_hanoi_foodtour_1',
            authorName: 'Linsie',
            content: 'Lịch trình ăn uống này phải lưu lại mới được!',
            createdAtLabel: '1 giờ trước',
            avatar: AppImages.woman4,
          ),
        ],
        accentColor: Color(0xFFE5484D),
        images: [AppImages.hanoiOld, AppImages.bunCha],
        authorAvatar: AppImages.woman1,
        isTripShare: true,
        tripId: 'trip_hanoi_foodtour_2026',
        tripDays: 2,
        tripStops: 12,
        tripMembers: 3,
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
  }) async {
    final id = 'post_${DateTime.now().millisecondsSinceEpoch}';
    return FeedPost(
      id: id,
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
      images: [rotatingPhotoFor(id)],
    );
  }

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
    String? placeId,
    bool locationVerified = false,
  }) async {
    // Sao theo đúng bảng server (`checkin_stars_for`): camera+xác thực=5,
    // camera=3, thư viện+xác thực=2, thư viện=1. Trước đây mock trả 10/5
    // (số cũ, sai bảng server).
    if (!hasPhoto) return locationVerified ? 2 : 1;
    return locationVerified ? 5 : 3;
  }

  @override
  Future<List<FeedEvent>> getFeedEvents() async => [
    // Mẫu demo: khi chạy bằng dữ liệu mẫu thì section
    // "Sự kiện sắp tới" vẫn hiện để xem/thử UI; backend thật trả danh
    // sách từ bảng events.
    FeedEvent(
      id: 'evt_lantern_hoian',
      title: 'Lễ hội Đèn lồng Quốc tế Hội An 2026',
      kind: 'event',
      city: 'Hội An',
      startTime: DateTime(2026, 12, 25, 18, 0),
    ),
    FeedEvent(
      id: 'evt_food_hanoi',
      title: 'Lễ hội Ẩm thực đường phố Hà Nội',
      kind: 'event',
      city: 'Hà Nội',
      startTime: DateTime(2026, 12, 27, 17, 0),
    ),
  ];

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) async {}

  @override
  Future<void> recordImpressions(List<String> contentIds) async {}
}

class RemoteFeedRepository implements FeedRepository {
  RemoteFeedRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    // lưu response để hiển thị lại khi mất mạng.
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

    return rawFeed
        .map(
          (raw) => remoteFeedItemToPost(
            raw as Map<String, dynamic>,
            userNames,
            placeNames,
          ),
        )
        .toList();
  }

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.usersTopActive,
    );
    final raw = res.data ?? const [];
    return [
      for (var i = 0; i < raw.length; i++)
        // Không chèn tên placeholder ở đây: TopActiveUser.fromJson tự
        // đọc tên lồng trong `user.displayName`.
        TopActiveUser.fromJson({
          ...(raw[i] as Map<String, dynamic>),
          'rank': (raw[i] as Map<String, dynamic>)['rank'] ?? (i + 1),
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
    final newId =
        m['id'] as String? ?? 'post_${DateTime.now().millisecondsSinceEpoch}';
    return FeedPost(
      id: newId,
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
      images: [rotatingPhotoFor(newId)],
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
    // Lưu ý: backend KHÔNG có
    // POST /posts/{id}/save (trả 404) — lưu bài dùng contract có sẵn
    // POST /saved-posts {postId} + DELETE /saved-posts/{savedId}.
    if (!currentSaved) {
      try {
        await _dioClient.dio.post<Map<String, dynamic>>(
          ApiConfig.savedPosts,
          data: {'postId': postId},
        );
      } on DioException catch (e) {
        // 409 = đã lưu trước đó (server chặn trùng) -> coi như đã lưu.
        if (e.response?.statusCode == 409) return true;
        rethrow;
      }
      return true;
    }
    // Bỏ lưu: cần savedId (server không có DELETE theo postId) nên
    // liệt kê /saved-posts rồi xóa đúng dòng.
    final listRes = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.savedPosts,
      queryParameters: const {'limit': 100},
    );
    String? savedId;
    for (final raw in listRes.data ?? const []) {
      if (raw is Map<String, dynamic> &&
          (raw['postId'] as String?) == postId) {
        savedId = raw['id'] as String?;
        break;
      }
    }
    if (savedId == null || savedId.isEmpty) return false;
    try {
      await _dioClient.dio.delete<void>(
        '${ApiConfig.savedPosts}/$savedId',
      );
    } on DioException catch (e) {
      // 404 = dòng đã bị xóa ở nơi khác -> coi như đã bỏ lưu.
      if (e.response?.statusCode == 404) return false;
      rethrow;
    }
    return false;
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
    String? placeId,
    bool locationVerified = false,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.checkins,
      data: {
        // Gửi id địa điểm thật thay vì hardcode 'hoan-kiem' như trước.
        'placeId': placeId ?? 'hoan-kiem',
        'caption': caption.isEmpty ? placeName : caption,
        'photoSource': hasPhoto ? 'camera' : 'library',
        // Cờ xác thực do client đo GPS thật (xem checkin_location.dart),
        // không hardcode true.
        'locationVerified': locationVerified,
        'visibility': isPublic ? 'public' : 'private',
      },
    );
    return (res.data?['starsAwarded'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<FeedEvent>> getFeedEvents() async {
    final res = await _dioClient.dio.get<List<dynamic>>(ApiConfig.feedEvents);
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(FeedEvent.fromJson)
        .toList();
  }

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.feedFeedback,
      data: {'contentId': contentId, 'action': action},
    );
  }

  @override
  Future<void> recordImpressions(List<String> contentIds) async {
    if (contentIds.isEmpty) return;
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.feedImpressions,
      data: {'contentIds': contentIds},
    );
  }
}

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  if (EnvConfig.useMock) return MockFeedRepository();
  return RemoteFeedRepository(ref.watch(dioClientProvider));
});
