import 'package:flutter/material.dart';

import '../../explore/data/explore_models.dart';
import '../../../shared/widgets/app_images.dart';

/// Ảnh có sẵn dùng để xoay vòng khi bài đăng / sản phẩm không có ảnh riêng
/// (trước đây mọi item từng fallback cùng 1 ảnh `travelPlan`).
/// (máy ảnh Nikon) nên feed/marketplace trông như lặp lại 1 ảnh.
/// Pool chỉ gồm ảnh có sẵn đã có trong [AppImages], không dùng placeholder.
const kRotatingRealPhotos = [
  AppImages.hanoiLake,
  AppImages.hanoiCathedral,
  AppImages.hanoiOld,
  AppImages.halong,
  AppImages.hoiAnLanterns,
  AppImages.hoiAnTown,
  AppImages.hueCitadel,
  AppImages.hueTemple,
  AppImages.saPaTerraces,
  AppImages.daNangBeach,
  AppImages.goldenBridge,
  AppImages.ninhBinh,
  AppImages.camping,
  AppImages.mountainClouds,
  AppImages.hiker,
];

/// Chọn 1 ảnh có sẵn theo `key` một cách xác định (deterministic): cùng key
/// luôn ra cùng ảnh, key khác nhau thường ra ảnh khác nhau — 2 bài liên
/// tiếp (id khác nhau) không trùng ảnh trừ khi hash trùng (hiếm, và chỉ
/// trùng 1 ảnh chứ không phải toàn bộ danh sách dùng chung 1 ảnh).
String rotatingPhotoFor(String key) {
  if (key.isEmpty) return kRotatingRealPhotos.first;
  var hash = 5381;
  for (final unit in key.codeUnits) {
    hash = ((hash << 5) + hash + unit) & 0x7fffffff;
  }
  return kRotatingRealPhotos[hash % kRotatingRealPhotos.length];
}

/// Nhóm model `FeedForYouPage`, `TopActiveUser`, `PublicTrip`.
class FeedComment {
  const FeedComment({
    required this.id,
    required this.authorName,
    required this.content,
    required this.createdAtLabel,
    this.avatar = '',
  });

  final String id;
  final String authorName;
  final String content;
  final String createdAtLabel;

  /// Ảnh avatar tác giả (asset local hoặc URL). Rỗng = dùng chữ cái.
  final String avatar;

  factory FeedComment.fromJson(Map<String, dynamic> json) => FeedComment(
    id: json['id'] as String? ?? '',
    authorName: json['authorName'] as String? ?? '',
    content: json['content'] as String? ?? '',
    createdAtLabel: json['createdAtLabel'] as String? ?? 'Vừa xong',
    avatar: json['avatar'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'authorName': authorName,
    'content': content,
    'createdAtLabel': createdAtLabel,
    'avatar': avatar,
  };
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.authorName,
    required this.authorHandle,
    required this.title,
    required this.placeName,
    required this.address,
    required this.category, // Chuyến đi, Nhà hàng, Đồ uống, Tham quan, Lưu trú
    required this.createdAtLabel,
    required this.caption,
    required this.rating,
    required this.reviewCount,
    required this.foodScore,
    required this.priceScore,
    required this.spaceScore,
    required this.serviceScore,
    required this.likeCount,
    required this.comments,
    required this.accentColor,
    this.images = const [],
    this.authorAvatar = '',
    this.isTripShare = false,
    this.tripId,
    this.tripDays,
    this.tripStops,
    this.tripMembers,
    this.isLiked = false,
    this.isSaved = false,
    this.isFollowingAuthor = false,
    this.feeling = '',
    this.attachedTripTitle = '',
    this.visibility = 'public',
  });

  final String id;
  final String authorName;
  final String authorHandle;
  final String title;
  final String placeName;
  final String address;
  final String category;
  final String createdAtLabel;
  final String caption;
  final double rating;
  final int reviewCount;
  final int foodScore;
  final int priceScore;
  final int spaceScore;
  final int serviceScore;
  final int likeCount;
  final List<FeedComment> comments;
  final Color accentColor;
  final List<String> images;

  /// Ảnh avatar tác giả bài đăng (asset local hoặc URL). Rỗng = chữ cái.
  final String authorAvatar;
  final bool isTripShare;
  final String? tripId;
  final int? tripDays;
  final int? tripStops;
  final int? tripMembers;
  final bool isLiked;
  final bool isSaved;
  final bool isFollowingAuthor;

  /// Cảm xúc gắn kèm khi đăng bài (vd '😊 Vui vẻ'), rỗng = không gắn.
  final String feeling;

  /// Tên chuyến đi gắn kèm bài thường (khác bài chia sẻ chuyến
  /// [isTripShare]): hiện thành chip trên thẻ, không đổi bố cục thẻ.
  final String attachedTripTitle;

  /// Quyền hiển thị bài đăng: `'friends'` (chỉ bạn bè xem được — mặc định
  /// cho bài đăng trên Profile cá nhân) hoặc `'public'` (cộng đồng).
  final String visibility;

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    // Thông tin trip có thể nằm ở top-level (`tripId` /
    // `trip_id`) hoặc lồng trong object `trip` ({id, title, days, stops,
    // members}) — backend đang bổ sung field dạng additive nên đọc cả
    // hai, và coi bài là chia sẻ trip khi có trip id dù flag
    // `isTripShare` chưa được trả.
    final trip = json['trip'] is Map
        ? Map<String, dynamic>.from(json['trip'] as Map)
        : const <String, dynamic>{};
    final tripId =
        (json['tripId'] as Object?)?.toString() ??
        (json['trip_id'] as Object?)?.toString() ??
        (trip['id'] as Object?)?.toString();
    // Cờ tường minh thắng: bài thường gắn kèm chuyến đi lưu
    // isTripShare=false kèm tripId mà vẫn giữ bố cục bài thường.
    // Thiếu cờ (backend cũ) thì có tripId coi như chia sẻ chuyến.
    final isTripShare =
        json['isTripShare'] as bool? ??
        (tripId != null && tripId.isNotEmpty);
    final images = (json['images'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    // Ảnh bìa trip backend trả kèm (`trip.coverImage`): dùng làm thumb
    // Ticket card khi bài không có ảnh riêng.
    final tripCover = (trip['coverImage'] as String?) ?? '';
    if (isTripShare && images.isEmpty && tripCover.isNotEmpty) {
      images.add(tripCover);
    }
    return FeedPost(
      id: json['id'] as String? ?? '',
      authorName: json['authorName'] as String? ?? '',
      authorHandle: json['authorHandle'] as String? ?? '',
      title: json['title'] as String? ?? '',
      placeName: json['placeName'] as String? ?? '',
      address: json['address'] as String? ?? '',
      category: json['category'] as String? ?? 'Tham quan',
      createdAtLabel: json['createdAtLabel'] as String? ?? '',
      caption: json['caption'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      foodScore: (json['foodScore'] as num?)?.toInt() ?? 0,
      priceScore: (json['priceScore'] as num?)?.toInt() ?? 0,
      spaceScore: (json['spaceScore'] as num?)?.toInt() ?? 0,
      serviceScore: (json['serviceScore'] as num?)?.toInt() ?? 0,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      comments: (json['comments'] as List<dynamic>? ?? const [])
          .map((c) => FeedComment.fromJson(c as Map<String, dynamic>))
          .toList(),
      accentColor: parseHexColor(json['accentColor'] as String?),
      images: images,
      authorAvatar: json['authorAvatar'] as String? ?? '',
      isTripShare: isTripShare,
      tripId: tripId,
      tripDays:
          (json['tripDays'] as num?)?.toInt() ??
          (trip['days'] as num?)?.toInt() ??
          (trip['dayCount'] as num?)?.toInt(),
      tripStops:
          (json['tripStops'] as num?)?.toInt() ??
          (trip['stops'] as num?)?.toInt() ??
          (trip['stopCount'] as num?)?.toInt(),
      tripMembers:
          (json['tripMembers'] as num?)?.toInt() ??
          (trip['members'] as num?)?.toInt() ??
          (trip['memberCount'] as num?)?.toInt() ??
          (trip['member_count'] as num?)?.toInt(),
      isLiked: json['isLiked'] as bool? ?? false,
      isSaved: json['isSaved'] as bool? ?? false,
      feeling: json['feeling'] as String? ?? '',
      attachedTripTitle: json['attachedTripTitle'] as String? ?? '',
      visibility: json['visibility'] as String? ?? 'public',
    );
  }

  /// JSON lưu local (`tp_v1_posts`): ảnh chỉ giữ đường dẫn asset hoặc
  /// đường dẫn tương đối `user_media/...`, không bao giờ nhúng base64.
  Map<String, dynamic> toJson() => {
    'id': id,
    'authorName': authorName,
    'authorHandle': authorHandle,
    'authorAvatar': authorAvatar,
    'title': title,
    'placeName': placeName,
    'address': address,
    'category': category,
    'createdAtLabel': createdAtLabel,
    'caption': caption,
    'rating': rating,
    'reviewCount': reviewCount,
    'foodScore': foodScore,
    'priceScore': priceScore,
    'spaceScore': spaceScore,
    'serviceScore': serviceScore,
    'likeCount': likeCount,
    'comments': [for (final c in comments) c.toJson()],
    'accentColor':
        '#${accentColor.toARGB32().toRadixString(16).padLeft(8, '0')}',
    'images': images,
    'isTripShare': isTripShare,
    'tripId': tripId,
    'tripDays': tripDays,
    'tripStops': tripStops,
    'tripMembers': tripMembers,
    'isLiked': isLiked,
    'isSaved': isSaved,
    'feeling': feeling,
    'attachedTripTitle': attachedTripTitle,
    'visibility': visibility,
  };

  FeedPost copyWith({
    int? likeCount,
    List<FeedComment>? comments,
    bool? isLiked,
    bool? isSaved,
    bool? isFollowingAuthor,
    String? visibility,
  }) => FeedPost(
    id: id,
    authorName: authorName,
    authorHandle: authorHandle,
    title: title,
    placeName: placeName,
    address: address,
    category: category,
    createdAtLabel: createdAtLabel,
    caption: caption,
    rating: rating,
    reviewCount: reviewCount,
    foodScore: foodScore,
    priceScore: priceScore,
    spaceScore: spaceScore,
    serviceScore: serviceScore,
    likeCount: likeCount ?? this.likeCount,
    comments: comments ?? this.comments,
    accentColor: accentColor,
    images: images,
    authorAvatar: authorAvatar,
    isTripShare: isTripShare,
    tripId: tripId,
    tripDays: tripDays,
    tripStops: tripStops,
    tripMembers: tripMembers,
    isLiked: isLiked ?? this.isLiked,
    isSaved: isSaved ?? this.isSaved,
    isFollowingAuthor: isFollowingAuthor ?? this.isFollowingAuthor,
    feeling: feeling,
    attachedTripTitle: attachedTripTitle,
    visibility: visibility ?? this.visibility,
  );
}

class TopActiveUser {
  const TopActiveUser({
    required this.rank,
    required this.id,
    required this.name,
    required this.checkinCount,
    required this.avatarColor,
    this.avatar = '',
    this.isFollowing = false,
  });

  final int rank;
  final String id;
  final String name;
  final int checkinCount;
  final Color avatarColor;

  /// Ảnh avatar (asset local hoặc URL). Rỗng = dùng chữ cái.
  final String avatar;
  final bool isFollowing;

  factory TopActiveUser.fromJson(Map<String, dynamic> json) {
    const palette = [Color(0xFFE5484D), Color(0xFF8B5CF6), Color(0xFF22A06B)];
    final rank = (json['rank'] as num?)?.toInt() ?? 1;
    // shape thật GET /users/top-active (đã kiểm chứng bằng
    // response thật: `{user: {id, username, displayName,
    // avatarUrl,...}, checkinCount: N}` — tên lồng trong `user`, KHÔNG
    // nằm ở top-level. Đọc vào trong trước, chỉ fallback top-level rồi
    // mới tới 'Bạn đồng hành' khi server thật sự không trả tên.
    // (Bỏ qua giá trị 'Bạn đồng hành' ở top-level vì đó là placeholder
    // mà repository từng tự chèn khi chưa đọc được tên.)
    final nested = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : const <String, dynamic>{};
    String? nonEmpty(Object? v) {
      final s = (v as String?)?.trim();
      return (s != null && s.isNotEmpty && s != 'Bạn đồng hành') ? s : null;
    }

    final name =
        nonEmpty(nested['displayName']) ??
        nonEmpty(nested['username']) ??
        nonEmpty(nested['name']) ??
        nonEmpty(json['displayName']) ??
        nonEmpty(json['name']) ??
        nonEmpty(json['username']) ??
        'Bạn đồng hành';
    return TopActiveUser(
      rank: rank,
      id:
          (nested['id'] as Object?)?.toString() ??
          (json['id'] as Object?)?.toString() ??
          '',
      name: name,
      checkinCount:
          (json['checkinCount'] as num?)?.toInt() ??
          (json['checkin_count'] as num?)?.toInt() ??
          0,
      avatarColor: palette[(rank - 1).clamp(0, palette.length - 1)],
      avatar:
          (nested['avatarUrl'] as String?) ?? (json['avatar'] as String?) ?? '',
    );
  }

  TopActiveUser copyWith({bool? isFollowing}) => TopActiveUser(
    rank: rank,
    id: id,
    name: name,
    checkinCount: checkinCount,
    avatarColor: avatarColor,
    avatar: avatar,
    isFollowing: isFollowing ?? this.isFollowing,
  );
}

/// Sự kiện trong feed (`GET /v1/api/feed/events`).
///
/// Backend trả các sự kiện SẮP TỚI từ bảng events (xếp theo giờ bắt đầu,
/// tối đa 10) — sự kiện đã qua không trả. Parse chịu thiếu field.
class FeedEvent {
  const FeedEvent({
    required this.id,
    this.title = '',
    this.kind = '',
    this.city = '',
    this.startTime,
    this.placeId,
  });

  final String id;
  final String title;
  final String kind;
  final String city;

  /// Giờ bắt đầu (ISO 8601 từ server) — null khi server không trả.
  final DateTime? startTime;
  final String? placeId;

  factory FeedEvent.fromJson(Map<String, dynamic> json) => FeedEvent(
    id: json['id'] as String? ?? '',
    title: (json['title'] as String?) ?? (json['name'] as String?) ?? '',
    kind: json['kind'] as String? ?? '',
    city: (json['city'] as String?) ?? '',
    startTime: json['startTime'] is String
        ? DateTime.tryParse(json['startTime'] as String)
        : null,
    placeId: json['placeId'] as String?,
  );

  /// Nhãn ngày/giờ ngắn để hiển thị trên thẻ sự kiện (vd "25/12 · 18:00").
  String get dateLabel {
    final s = startTime;
    if (s == null) return city;
    final date =
        '${s.day.toString().padLeft(2, '0')}/${s.month.toString().padLeft(2, '0')}';
    final time =
        '${s.hour.toString().padLeft(2, '0')}:${s.minute.toString().padLeft(2, '0')}';
    return city.isEmpty ? '$date · $time' : '$date · $time · $city';
  }
}
