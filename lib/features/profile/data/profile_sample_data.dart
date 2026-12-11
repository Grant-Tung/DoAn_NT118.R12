import '../../../shared/widgets/app_images.dart';

/// Dữ liệu mẫu cho trang cá nhân dạng travel blogger (demo offline).
///
/// Các tab Bài viết / Chuyến đi / Đã lưu / Đánh giá dùng dữ liệu thật
/// trước (bài của mình trên Feed, chuyến đi của tôi, địa điểm đã lưu),
/// phần còn thiếu được bổ sung bằng các mục mẫu dưới đây để lưới và
/// danh sách luôn đầy khi quay demo. Mọi mục mẫu đều bấm mở được nội
/// dung thật (xem ảnh, chi tiết địa điểm/món ăn, chuyến công khai).

/// Một ô ảnh trong lưới Bài viết.
class ProfilePhotoTile {
  const ProfilePhotoTile({
    required this.images,
    required this.title,
    this.subtitle = '',
    this.postId,
    this.placeId,
  });

  /// Ảnh của bài (ô lưới hiện ảnh đầu, badge nếu có từ 2 ảnh).
  final List<String> images;
  final String title;
  final String subtitle;

  /// Bài thật trên Feed: bấm mở chi tiết bài. Null = ô mẫu, mở xem ảnh.
  final String? postId;

  /// Địa điểm liên quan để thẻ đáy của trình xem ảnh mở được chi tiết.
  final String? placeId;

  String get cover => images.isEmpty ? AppImages.fallbackPhoto : images.first;
}

/// Một thẻ chuyến đi trong tab Chuyến đi.
class ProfileTripEntry {
  const ProfileTripEntry({
    required this.title,
    required this.metaLabel,
    required this.totalLabel,
    required this.coverImage,
    required this.route,
  });

  final String title;

  /// Ngày đi + số ngày, vd '12.12 → 14.12.2026 · 3 ngày'.
  final String metaLabel;

  /// Tổng chi đã định dạng, vd '9,87 triệu'.
  final String totalLabel;
  final String coverImage;

  /// Route mở khi chạm thẻ ('`/trips/<id>`' hoặc '`/shared-trip/<id>`').
  final String route;
}

/// Một mục trong tab Đã lưu (địa điểm hoặc quán ăn).
class ProfileSavedEntry {
  const ProfileSavedEntry({
    required this.title,
    required this.subtitle,
    required this.image,
    required this.route,
    this.rating,
  });

  final String title;
  final String subtitle;
  final String image;
  final String route;
  final double? rating;
}

/// Một đánh giá đã viết trong tab Đánh giá.
class ProfileReviewEntry {
  const ProfileReviewEntry({
    required this.placeName,
    required this.stars,
    required this.content,
    required this.timeLabel,
    required this.route,
    this.image = '',
  });

  final String placeName;
  final int stars;
  final String content;
  final String timeLabel;
  final String route;
  final String image;
}

/// Ảnh mẫu bổ sung cho lưới Bài viết (12 ô, không lặp ảnh kề nhau).
/// [offset] xoay danh sách theo từng tác giả để mỗi trang một khác.
List<ProfilePhotoTile> samplePhotoTiles({int offset = 0}) {
  const tiles = <ProfilePhotoTile>[
    ProfilePhotoTile(
      images: [AppImages.hueTemple, AppImages.hueCitadel],
      title: 'Chùa Thiên Mụ lúc hoàng hôn',
      subtitle: 'Huế',
      placeId: 'p_hue_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.coffee, AppImages.hanoiOld],
      title: 'Cà phê trứng buổi sáng',
      subtitle: 'Phố cổ Hà Nội',
      placeId: 'p_hanoi_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.mountainClouds, AppImages.saPaTerraces],
      title: 'Săn mây trên ruộng bậc thang',
      subtitle: 'Sa Pa',
      placeId: 'p_sapa_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.hoiAnLanterns, AppImages.hoiAnTown],
      title: 'Đèn lồng phố cổ',
      subtitle: 'Hội An',
      placeId: 'p_hoian_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.bunCha, AppImages.pho],
      title: 'Foodtour Hà Nội một ngày',
      subtitle: 'Hà Nội',
      placeId: 'p_hanoi_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.halong, AppImages.halongKayak],
      title: 'Chèo kayak giữa vịnh',
      subtitle: 'Hạ Long',
      placeId: 'p_halong_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.camping, AppImages.mountainClouds],
      title: 'Đêm cắm trại săn mây',
      subtitle: 'Đà Lạt',
      placeId: 'p_dalat_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.goldenBridge, AppImages.daNangBeach],
      title: 'Cầu Vàng ngày nắng đẹp',
      subtitle: 'Đà Nẵng',
      placeId: 'p_danang_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.hanoiLake],
      title: 'Hồ Gươm sáng sớm',
      subtitle: 'Hà Nội',
      placeId: 'p_hanoi_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.hotpot, AppImages.seafood],
      title: 'Lẩu nóng ngày se lạnh',
      subtitle: 'Đà Lạt',
      placeId: 'p_dalat_2',
    ),
    ProfilePhotoTile(
      images: [AppImages.ninhBinh],
      title: 'Tràng An mùa nước trong',
      subtitle: 'Ninh Bình',
      placeId: 'p_ninhbinh_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.friendsSea, AppImages.daNangBeach],
      title: 'Đi biển cùng hội bạn',
      subtitle: 'Đà Nẵng',
      placeId: 'p_danang_1',
    ),
    ProfilePhotoTile(
      images: [AppImages.haGiang],
      title: 'Cung đường Hà Giang',
      subtitle: 'Hà Giang',
    ),
    ProfilePhotoTile(
      images: [AppImages.banhMi, AppImages.market],
      title: 'Bánh mì và chợ sáng',
      subtitle: 'Sài Gòn',
    ),
    ProfilePhotoTile(
      images: [AppImages.hanoiTrainStreet, AppImages.hanoiCathedral],
      title: 'Phố đường tàu chiều cuối tuần',
      subtitle: 'Hà Nội',
      placeId: 'p_hanoi_4',
    ),
    ProfilePhotoTile(
      images: [AppImages.banGioc],
      title: 'Thác Bản Giốc mùa nước đổ',
      subtitle: 'Cao Bằng',
    ),
  ];
  if (tiles.isEmpty) return tiles;
  final start = offset.abs() % tiles.length;
  return [...tiles.sublist(start), ...tiles.sublist(0, start)];
}

/// Chuyến đi công khai mẫu cho trang người khác (bấm mở chuyến thật
/// trên Feed qua route `/shared-trip/<id>`).
List<ProfileTripEntry> samplePublicTrips({int offset = 0}) {
  const trips = <ProfileTripEntry>[
    ProfileTripEntry(
      title: 'Huế 3N2D 2026',
      metaLabel: '12.12 → 14.12.2026 · 3 ngày',
      totalLabel: '9,87 triệu',
      coverImage: AppImages.hueTemple,
      route: '/shared-trip/trip_hue_2026',
    ),
    ProfileTripEntry(
      title: 'Đà Lạt 2N1Đ săn mây',
      metaLabel: '20.12 → 21.12.2026 · 2 ngày',
      totalLabel: '2,90 triệu',
      coverImage: AppImages.mountainClouds,
      route: '/shared-trip/trip_dalat_2026',
    ),
    ProfileTripEntry(
      title: 'Hà Nội Foodtour 2N1Đ',
      metaLabel: '27.12 → 28.12.2026 · 2 ngày',
      totalLabel: '2,48 triệu',
      coverImage: AppImages.hanoiOld,
      route: '/shared-trip/trip_hanoi_foodtour_2026',
    ),
    ProfileTripEntry(
      title: 'Quảng Trị 4N3Đ dọc biển',
      metaLabel: '03.01 → 06.01.2027 · 4 ngày',
      totalLabel: '2,95 triệu',
      coverImage: AppImages.daNangBeach,
      route: '/shared-trip/trip_quangtri_2026',
    ),
  ];
  if (trips.isEmpty) return trips;
  final start = offset.abs() % trips.length;
  return [...trips.sublist(start), ...trips.sublist(0, start)];
}

/// Địa điểm đã lưu mẫu (fallback khi chưa lưu gì thật).
const sampleSavedPlaces = <ProfileSavedEntry>[
  ProfileSavedEntry(
    title: 'Chùa Thiên Mụ',
    subtitle: 'Huế · Tham quan',
    image: AppImages.hueTemple,
    route: '/place/p_hue_1',
    rating: 4.8,
  ),
  ProfileSavedEntry(
    title: 'Hồ Hoàn Kiếm',
    subtitle: 'Hà Nội · Tham quan',
    image: AppImages.hanoiLake,
    route: '/place/p_hanoi_1',
    rating: 4.9,
  ),
  ProfileSavedEntry(
    title: 'Phố cổ Hội An',
    subtitle: 'Hội An · Tham quan',
    image: AppImages.hoiAnLanterns,
    route: '/place/p_hoian_1',
    rating: 4.9,
  ),
  ProfileSavedEntry(
    title: 'Ruộng bậc thang Sa Pa',
    subtitle: 'Sa Pa · Thiên nhiên',
    image: AppImages.saPaTerraces,
    route: '/place/p_sapa_1',
    rating: 4.8,
  ),
  ProfileSavedEntry(
    title: 'Vịnh Hạ Long',
    subtitle: 'Quảng Ninh · Thiên nhiên',
    image: AppImages.halong,
    route: '/place/p_halong_1',
    rating: 4.9,
  ),
];

/// Quán ăn đã lưu mẫu (fallback khi chưa có dữ liệu thật).
const sampleSavedFoods = <ProfileSavedEntry>[
  ProfileSavedEntry(
    title: 'Bún chả 74 Hàng Quạt',
    subtitle: 'Hà Nội · Bún chả',
    image: AppImages.bunCha,
    route: '/food/f_hn_2',
    rating: 4.7,
  ),
  ProfileSavedEntry(
    title: 'Cà phê trứng Giảng',
    subtitle: 'Hà Nội · Cà phê',
    image: AppImages.coffee,
    route: '/food/f_hn_5',
    rating: 4.8,
  ),
  ProfileSavedEntry(
    title: 'Lẩu gà lá é',
    subtitle: 'Đà Lạt · Lẩu',
    image: AppImages.hotpot,
    route: '/food/f_dl_3',
    rating: 4.6,
  ),
  ProfileSavedEntry(
    title: 'Phở Cồ Thăng Long',
    subtitle: 'Hà Nội · Phở',
    image: AppImages.pho,
    route: '/food/f_hn_3',
    rating: 4.8,
  ),
];

/// Đánh giá mẫu đã viết (dữ liệu demo của tài khoản blogger).
/// [offset] xoay danh sách theo từng tác giả.
List<ProfileReviewEntry> sampleReviews({int offset = 0}) {
  const reviews = <ProfileReviewEntry>[
    ProfileReviewEntry(
      placeName: 'Chùa Thiên Mụ',
      stars: 5,
      content:
          'Đến lúc 17h là đẹp nhất, nắng xiên qua tháp Phước Duyên, '
          'sông Hương lặng và rất ít người. Nhớ đi bộ xuống bến thuyền.',
      timeLabel: '2 tuần trước',
      route: '/place/p_hue_1',
      image: AppImages.hueTemple,
    ),
    ProfileReviewEntry(
      placeName: 'Hồ Hoàn Kiếm',
      stars: 5,
      content:
          'Sáng sớm đi một vòng hồ, ghé cà phê trứng rồi ăn bún chả '
          'là trọn combo Hà Nội. Cuối tuần phố đi bộ đông nhưng vui.',
      timeLabel: '1 tháng trước',
      route: '/place/p_hanoi_1',
      image: AppImages.hanoiLake,
    ),
    ProfileReviewEntry(
      placeName: 'Phố cổ Hội An',
      stars: 5,
      content:
          'Đèn lồng lên đèn từ 18h, chụp góc nào cũng đẹp. Nên ở lại '
          'một đêm thay vì đi về trong ngày từ Đà Nẵng.',
      timeLabel: '1 tháng trước',
      route: '/place/p_hoian_1',
      image: AppImages.hoiAnLanterns,
    ),
    ProfileReviewEntry(
      placeName: 'Ruộng bậc thang Sa Pa',
      stars: 4,
      content:
          'Mùa lúa chín vàng rực nhưng đường xuống bản hơi trơn sau mưa. '
          'Đi giày bám tốt và mang theo áo khoác mỏng.',
      timeLabel: '2 tháng trước',
      route: '/place/p_sapa_1',
      image: AppImages.saPaTerraces,
    ),
    ProfileReviewEntry(
      placeName: 'Vịnh Hạ Long',
      stars: 5,
      content:
          'Chèo kayak buổi sáng nước êm, hang Luồn rất đáng đi. '
          'Đặt tour sớm để chọn được thuyền ít khách.',
      timeLabel: '3 tháng trước',
      route: '/place/p_halong_1',
      image: AppImages.halongKayak,
    ),
  ];
  if (reviews.isEmpty) return reviews;
  final start = offset.abs() % reviews.length;
  return [...reviews.sublist(start), ...reviews.sublist(0, start)];
}
