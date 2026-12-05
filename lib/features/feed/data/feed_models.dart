import 'package:flutter/material.dart';

import '../../explore/data/explore_models.dart';

/// Khớp nhóm model `FeedForYouPage`, `TopActiveUser`, `PublicTrip` trong mục 6 đặc tả.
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

  factory FeedPost.fromJson(Map<String, dynamic> json) => FeedPost(
    id: json['id'] as String? ?? '',
    authorName: json['authorName'] as String? ?? '',
    authorHandle: json['authorHandle'] as String? ?? '',
    title: json['title'] as String? ?? '',
    placeName: json['placeName'] as String? ?? '',
    address: json['address'] as String? ?? '',
    category: json['category'] as String? ?? 'Tham quan',
    createdAtLabel: json['createdAtLabel'] as String? ?? '',
    caption: json['caption'] as String? ?? '',
    rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
    reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
    foodScore: (json['foodScore'] as num?)?.toInt() ?? 5,
    priceScore: (json['priceScore'] as num?)?.toInt() ?? 5,
    spaceScore: (json['spaceScore'] as num?)?.toInt() ?? 5,
    serviceScore: (json['serviceScore'] as num?)?.toInt() ?? 5,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    comments: (json['comments'] as List<dynamic>? ?? const [])
        .map((c) => FeedComment.fromJson(c as Map<String, dynamic>))
        .toList(),
    accentColor: parseHexColor(json['accentColor'] as String?),
    images: (json['images'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList(),
    authorAvatar: json['authorAvatar'] as String? ?? '',
    isTripShare: json['isTripShare'] as bool? ?? false,
    tripId: json['tripId'] as String?,
    tripDays: (json['tripDays'] as num?)?.toInt(),
    tripStops: (json['tripStops'] as num?)?.toInt(),
    tripMembers: (json['tripMembers'] as num?)?.toInt(),
    isLiked: json['isLiked'] as bool? ?? false,
    isSaved: json['isSaved'] as bool? ?? false,
  );

  FeedPost copyWith({
    int? likeCount,
    List<FeedComment>? comments,
    bool? isLiked,
    bool? isSaved,
    bool? isFollowingAuthor,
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
    return TopActiveUser(
      rank: rank,
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      checkinCount: (json['checkinCount'] as num?)?.toInt() ?? 0,
      avatarColor: palette[(rank - 1).clamp(0, palette.length - 1)],
      avatar: json['avatar'] as String? ?? '',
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
