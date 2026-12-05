import 'package:flutter/material.dart';

/// Plain data models for mock content. Field values come verbatim from the
/// 15 real screenshots (see mock_data.dart). No backend, no real user data.

class Place {
  const Place({
    required this.name,
    required this.rating,
    required this.reviewCount,
    required this.address,
    required this.image,
    this.bookmarked = false,
  });
  final String name;
  final double rating;
  final String reviewCount; // e.g. "12.641" (kept as printed)
  final String address;
  final String image; // assets/images/placeholders/...
  final bool bookmarked;
}

class SubRating {
  const SubRating(this.label, this.value);
  final String label; // Đồ ăn / Giá cả / Không gian / Dịch vụ
  final int value; // 0-5
}

class FeedPost {
  const FeedPost({
    required this.author,
    required this.authorAvatarColor,
    required this.time,
    required this.placeName,
    this.placeRating,
    this.placeReviewCount,
    required this.address,
    required this.subRatings,
    required this.images,
    required this.likes,
    required this.comments,
    this.reviewText,
    this.sharedTrip,
  });
  final String author;
  final Color authorAvatarColor; // placeholder avatar tint
  final String time; // e.g. "4 thg 12, 2026 16:41"
  final String placeName;
  final double? placeRating;
  final String? placeReviewCount;
  final String address;
  final List<SubRating> subRatings;
  final List<String> images;
  final int likes;
  final int comments;
  final String? reviewText;
  final SharedTrip? sharedTrip;
}

class SharedTrip {
  const SharedTrip({
    required this.title,
    required this.city,
    required this.days,
    required this.stops,
    required this.people,
    required this.description,
    required this.image,
  });
  final String title; // Huế 3N2D 2026
  final String city; // Huế
  final int days;
  final int stops;
  final int people;
  final String description;
  final String image;
}

class TripStop {
  const TripStop({
    required this.time,
    required this.name,
    required this.address,
    required this.category,
    this.price,
  });
  final String time; // 05:30
  final String name;
  final String address;
  final String category; // food | transport | stay | landmark | temple | activity | shopping | other
  final String? price; // e.g. "200 N đ", "1,13 Tr đ"
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.name,
    required this.checkins,
    required this.avatarColor,
  });
  final int rank;
  final String name;
  final int checkins;
  final Color avatarColor;
}

class ChatThread {
  const ChatThread({
    required this.name,
    required this.preview,
    required this.day,
    required this.isPengoo,
    this.avatarColor,
  });
  final String name;
  final String preview;
  final String day; // Th 6
  final bool isPengoo;
  final Color? avatarColor;
}

class Destination {
  const Destination({required this.name, required this.country, required this.image});
  final String name;
  final String country; // Việt Nam
  final String image;
}

class ExpenseCategory {
  const ExpenseCategory({required this.label, required this.icon, required this.color});
  final String label; // Ăn uống / Di chuyển / Lưu trú / Hoạt động / Mua sắm / Khác
  final IconData icon;
  final Color color;
}

// ---- Batch 2 models (spec §14.8) ----

class TourActivity {
  const TourActivity({
    required this.name,
    required this.price,
    required this.rating,
    required this.reviewCount,
    required this.image,
  });
  final String name;
  final String price; // e.g. "119.802 VND"
  final double rating;
  final String reviewCount;
  final String image;
}

class PlaceReview {
  const PlaceReview({
    required this.author,
    required this.authorAvatarColor,
    required this.time,
    required this.placeName,
    required this.rating,
    required this.reviewCount,
    required this.text,
    this.subRatings = const [],
    required this.likes,
    required this.comments,
    required this.images,
  });
  final String author;
  final Color authorAvatarColor;
  final String time;
  final String placeName;
  final double rating;
  final String reviewCount;
  final String text;
  final List<SubRating> subRatings;
  final int likes;
  final int comments;
  final List<String> images;
}

class NearbyPlace {
  const NearbyPlace({
    required this.name,
    required this.rating,
    required this.reviewCount,
    required this.distance,
    required this.address,
    required this.image,
  });
  final String name;
  final double rating;
  final String reviewCount;
  final String distance; // e.g. "193 m"
  final String address;
  final String image;
}
