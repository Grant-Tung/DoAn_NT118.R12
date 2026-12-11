import 'package:flutter/material.dart';

import '../../../shared/widgets/app_images.dart';

/// Ảnh món ăn khi server không trả ảnh: `FoodOut` của backend không có
/// field `image` nên `fromJson` trước đây mặc định mọi món đều là ảnh tô
/// phở — trên máy thật (real mode) Kem Tràng Tiền và Bún chả 74 cùng
/// hiện 1 ảnh phở. Map theo tên món, khớp đúng ảnh mock đã có sẵn
/// (MockExploreRepository): Kem -> chợ, Bún chả -> bún chả, Phở -> phở...
String foodImageFor(String foodName) {
  final name = foodName.toLowerCase();
  if (name.contains('kem')) return AppImages.market;
  if (name.contains('chợ')) return AppImages.market;
  if (name.contains('bún chả') || name.contains('bún')) {
    return AppImages.bunCha;
  }
  if (name.contains('phở')) return AppImages.pho;
  if (name.contains('bánh bèo') ||
      name.contains('nậm') ||
      name.contains('lọc')) {
    return AppImages.noodle;
  }
  if (name.contains('bánh mì')) return AppImages.banhMi;
  if (name.contains('cà phê') || name.contains('coffee')) {
    return AppImages.coffee;
  }
  // 'ốc' phải là 1 từ nguyên vẹn — contains thường khớp nhầm bên trong
  // từ khác, vd 'Quốc' (xem _hasWord trong stop_photo.dart).
  if (name.contains('hải sản') ||
      name.split(RegExp(r'[^\p{L}]+', unicode: true)).contains('ốc')) {
    return AppImages.seafood;
  }
  if (name.contains('lẩu')) return AppImages.hotpot;
  return AppImages.pho;
}

Color parseHexColor(String? raw, {Color fallback = const Color(0xFF10A3FE)}) {
  if (raw == null || raw.isEmpty) return fallback;
  final clean = raw.replaceFirst('#', '');
  final normalized = clean.length == 6 ? 'FF$clean' : clean;
  final value = int.tryParse(normalized, radix: 16);
  return value != null ? Color(value) : fallback;
}

/// Nhóm model `CityWeather`, `CityStoryGroup`, `CityStoryItem`,
/// địa điểm và món ăn.
class PlaceSummary {
  const PlaceSummary({
    required this.id,
    required this.name,
    required this.city,
    required this.category,
    required this.address,
    required this.rating,
    required this.reviewCount,
    required this.lat,
    required this.lng,
    required this.openHours,
    required this.description,
    required this.accentColor,
    this.foodScore = 4.6,
    this.priceScore = 4.5,
    this.spaceScore = 4.7,
    this.serviceScore = 4.6,
    this.isSaved = false,
    this.image = 'assets/images/places/hanoi_lake.jpg',
    this.gallery = const [],
    this.originalName,
    this.itineraryCount = 154,
  });

  final String id;
  final String name;
  final String city;
  final String category;
  final String address;
  final double rating;
  final int reviewCount;
  final double lat;
  final double lng;
  final String openHours;
  final String description;
  final Color accentColor;
  final double foodScore;
  final double priceScore;
  final double spaceScore;
  final double serviceScore;
  final bool isSaved;
  final String image;

  /// Ảnh gallery của địa điểm (ảnh đầu tiên nên là [image]).
  /// Mặc định rỗng — UI tự fallback thành `[image]`.
  final List<String> gallery;
  final String? originalName;
  final int itineraryCount;

  factory PlaceSummary.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final city = json['city'] as String? ?? '';
    final category = json['category'] as String? ?? 'Tham quan';
    return PlaceSummary(
      id: id,
      name: json['name'] as String? ?? '',
      city: city,
      category: category,
      address: (json['address'] as String?) ?? city,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      lat: (json['lat'] as num?)?.toDouble() ?? 21.0285,
      lng: (json['lng'] as num?)?.toDouble() ?? 105.8542,
      openHours: json['openHours'] as String? ?? 'Cả ngày',
      description: json['description'] as String? ?? '',
      accentColor: parseHexColor(json['accentColor'] as String?),
      foodScore: (json['foodScore'] as num?)?.toDouble() ?? 4.6,
      priceScore: (json['priceScore'] as num?)?.toDouble() ?? 4.5,
      spaceScore: (json['spaceScore'] as num?)?.toDouble() ?? 4.7,
      serviceScore: (json['serviceScore'] as num?)?.toDouble() ?? 4.6,
      isSaved: json['isSaved'] as bool? ?? false,
      // Server trả `coverImage` + `images` (PlaceOut); mock dùng `image`
      // + `gallery`. Đọc cả hai để gallery remote hiện ảnh có sẵn của server
      // thay vì rỗng.
      image:
          json['image'] as String? ??
          json['coverImage'] as String? ??
          (id.contains('nha-tho')
              ? 'assets/images/places/hanoi_cathedral.jpg'
              : id.contains('lang')
              ? 'assets/images/places/hanoi_mausoleum.jpg'
              : 'assets/images/places/hanoi_lake.jpg'),
      gallery:
          ((json['gallery'] as List<dynamic>?) ??
                  (json['images'] as List<dynamic>?) ??
                  const [])
              .map((e) => e.toString())
              .toList(),
      originalName: json['originalName'] as String?,
      itineraryCount: (json['itineraryCount'] as num?)?.toInt() ?? 154,
    );
  }

  PlaceSummary copyWith({
    bool? isSaved,
    String? description,
    List<String>? gallery,
    String? image,
  }) => PlaceSummary(
    id: id,
    name: name,
    city: city,
    category: category,
    address: address,
    rating: rating,
    reviewCount: reviewCount,
    lat: lat,
    lng: lng,
    openHours: openHours,
    description: description ?? this.description,
    accentColor: accentColor,
    foodScore: foodScore,
    priceScore: priceScore,
    spaceScore: spaceScore,
    serviceScore: serviceScore,
    isSaved: isSaved ?? this.isSaved,
    image: image ?? this.image,
    gallery: gallery ?? this.gallery,
    originalName: originalName,
    itineraryCount: itineraryCount,
  );
}

/// Một món trong thực đơn của quán (tên + giá VND).
class FoodMenuItem {
  const FoodMenuItem({required this.name, required this.priceVnd});

  final String name;
  final int priceVnd;

  factory FoodMenuItem.fromJson(Map<String, dynamic> json) => FoodMenuItem(
    name: json['name'] as String? ?? '',
    priceVnd:
        (json['priceVnd'] as num?)?.toInt() ??
        (json['price'] as num?)?.toInt() ??
        0,
  );
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.city,
    required this.placeName,
    required this.rating,
    required this.reviewCount,
    required this.ingredients,
    required this.howToEat,
    required this.regionalVariant,
    required this.accentColor,
    this.image = 'assets/images/food/pho.jpg',
    this.tags = const [],
    this.address = '',
    this.openHours = '',
    this.openLabel = '',
    this.distanceKm = 0,
    this.priceMinVnd = 0,
    this.priceMaxVnd = 0,
    this.lat = 0,
    this.lng = 0,
    this.menuItems = const [],
    this.isSaved = false,
  });

  final String id;
  final String name;
  final String city;
  final String placeName;
  final double rating;
  final int reviewCount;
  final List<String> ingredients;
  final String howToEat;
  final String regionalVariant;
  final Color accentColor;
  final String image;

  /// Nhãn lọc quán, vd `['Ăn đêm', 'Đặc sản']`, `['Cà phê']`,
  /// `['Nhà hàng']`. Rỗng khi server không trả.
  final List<String> tags;

  /// Địa chỉ ngắn của quán. Rỗng -> UI fallback [placeName].
  final String address;

  /// Giờ mở cửa, vd `'17:00 - 02:00'`. Rỗng khi chưa có dữ liệu.
  final String openHours;

  /// Nhãn trạng thái mở cửa, vd `'Đang mở'` / `'Mở đến 02:00'`.
  final String openLabel;

  /// Khoảng cách mẫu từ trung tâm thành phố (km). 0 = chưa có dữ liệu.
  final double distanceKm;

  /// Khoảng giá một người (VND). 0 = chưa có dữ liệu.
  final int priceMinVnd;
  final int priceMaxVnd;

  /// Tọa độ gần đúng của quán. 0 = chưa có dữ liệu.
  final double lat;
  final double lng;

  /// Thực đơn mẫu 3-4 món kèm giá. Rỗng khi server không trả.
  final List<FoodMenuItem> menuItems;

  final bool isSaved;

  FoodItem copyWith({
    bool? isSaved,
    List<String>? tags,
    String? address,
    String? openHours,
    String? openLabel,
    double? distanceKm,
    int? priceMinVnd,
    int? priceMaxVnd,
    double? lat,
    double? lng,
    List<FoodMenuItem>? menuItems,
    String? image,
  }) => FoodItem(
    id: id,
    name: name,
    city: city,
    placeName: placeName,
    rating: rating,
    reviewCount: reviewCount,
    ingredients: ingredients,
    howToEat: howToEat,
    regionalVariant: regionalVariant,
    accentColor: accentColor,
    image: image ?? this.image,
    tags: tags ?? this.tags,
    address: address ?? this.address,
    openHours: openHours ?? this.openHours,
    openLabel: openLabel ?? this.openLabel,
    distanceKm: distanceKm ?? this.distanceKm,
    priceMinVnd: priceMinVnd ?? this.priceMinVnd,
    priceMaxVnd: priceMaxVnd ?? this.priceMaxVnd,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    menuItems: menuItems ?? this.menuItems,
    isSaved: isSaved ?? this.isSaved,
  );

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final city = json['city'] as String? ?? '';
    final name = json['name'] as String? ?? '';
    return FoodItem(
      id: json['id'] as String? ?? '',
      name: name,
      city: city,
      placeName: (json['placeName'] as String?) ?? city,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      ingredients: (json['ingredients'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      howToEat:
          (json['howToEat'] as String?) ??
          (json['description'] as String?) ??
          '',
      regionalVariant: json['regionalVariant'] as String? ?? '',
      accentColor: parseHexColor(json['accentColor'] as String?),
      // Server không trả ảnh (FoodOut không có field image) -> map theo
      // tên món để 2 món không chung 1 ảnh phở (xem foodImageFor).
      image: json['image'] as String? ?? foodImageFor(name),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      address: json['address'] as String? ?? '',
      openHours: json['openHours'] as String? ?? '',
      openLabel: json['openLabel'] as String? ?? '',
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      priceMinVnd: (json['priceMinVnd'] as num?)?.toInt() ?? 0,
      priceMaxVnd: (json['priceMaxVnd'] as num?)?.toInt() ?? 0,
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      menuItems: (json['menuItems'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FoodMenuItem.fromJson)
          .toList(),
      isSaved: json['isSaved'] as bool? ?? false,
    );
  }
}

class CityWeather {
  const CityWeather({
    required this.city,
    required this.tempC,
    required this.feelsLikeC,
    required this.condition,
    required this.humidity,
    required this.windKmh,
    required this.aqiLabel,
  });

  final String city;
  final int tempC;
  final int feelsLikeC;
  final String condition;
  final int humidity;
  final int windKmh;
  final String aqiLabel;

  factory CityWeather.fromJson(Map<String, dynamic> json) {
    final aq = json['airQuality'] as Map<String, dynamic>?;
    final aqiVal = aq?['aqi'];
    return CityWeather(
      city: json['city'] as String? ?? 'Hà Nội',
      tempC:
          (json['tempC'] as num?)?.toInt() ??
          (json['temperature'] as num?)?.toInt() ??
          24,
      feelsLikeC:
          (json['feelsLikeC'] as num?)?.toInt() ??
          (json['feelsLike'] as num?)?.toInt() ??
          25,
      condition: json['condition'] as String? ?? 'Trời quang',
      humidity: (json['humidity'] as num?)?.toInt() ?? 68,
      windKmh:
          (json['windKmh'] as num?)?.toInt() ??
          (json['windSpeed'] as num?)?.toInt() ??
          12,
      aqiLabel:
          json['aqiLabel'] as String? ??
          (aqiVal != null ? 'AQI $aqiVal' : 'Tốt'),
    );
  }
}

class CityStoryGroup {
  const CityStoryGroup({
    required this.id,
    required this.city,
    required this.highlight,
    required this.color,
    this.viewed = false,
  });

  final String id;
  final String city;
  final String highlight;
  final Color color;
  final bool viewed;
}

class FriendMapPin {
  const FriendMapPin({
    required this.id,
    required this.name,
    required this.initials,
    required this.placeName,
    required this.tripTitle,
    required this.lat,
    required this.lng,
    required this.color,
  });

  final String id;
  final String name;
  final String initials;
  final String placeName;
  final String tripTitle;
  final double lat;
  final double lng;
  final Color color;
}
