import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'mock_models.dart';

/// Mock content — every string/number is copied verbatim from the 15 real
/// screenshots (phone_01..15) and spec sections 13-14. Nothing is invented.

class MockData {
  static const String img = 'assets/images/placeholders';

  // ---- Places around Hanoi (phone_09 / phone_10) ----
  static const List<Place> hanoiPlaces = [
    Place(
      name: 'Hồ Hoàn Kiếm',
      rating: 4.7,
      reviewCount: '12.641',
      address: 'Hoan Kiem, Ha Noi, Vietnam',
      image: '$img/lake.jpg',
    ),
    Place(
      name: 'Nhà Thờ Lớn Hà Nội',
      rating: 4.6,
      reviewCount: '7.586',
      address: '1 P. Nhà Thờ, Phường, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      image: '$img/cathedral.jpg',
    ),
    Place(
      name: 'Lăng Chủ tịch Hồ Chí Minh',
      rating: 4.5,
      reviewCount: '9.214',
      address: '1 Hùng Vương, Ba Đình, Hà Nội, Vietnam',
      image: '$img/mausoleum.jpg',
    ),
  ];

  static const List<Place> hanoiFoods = [
    Place(
      name: 'Kem Tràng Tiền',
      rating: 4.4,
      reviewCount: '12.542',
      address: '44 Tràng Tiền, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      image: '$img/street_food.jpg',
    ),
    Place(
      name: 'Bún chả 74 Hàng Quạt',
      rating: 4.3,
      reviewCount: '681',
      address: '74 P. Hàng Quạt, Phố cổ Hà Nội, Hoàn Kiếm, Hà Nội, Vietnam',
      image: '$img/noodle.jpg',
    ),
    Place(
      name: 'Phở Cồ Thăng Long',
      rating: 4.5,
      reviewCount: '3.208',
      address: '7 P. Mã Mây, Hoàn Kiếm, Hà Nội, Vietnam',
      image: '$img/noodle.jpg',
    ),
  ];

  // ---- Feed posts (phone_01 / 02 / 03 / 07) ----
  static const List<FeedPost> feedPosts = [
    FeedPost(
      author: 'Nhu Ngoc Nguyen',
      authorAvatarColor: Color(0xFF8B5CF6),
      time: '4 thg 12, 2026 16:41',
      placeName: 'Airdream Forest Station',
      placeRating: 4.4,
      placeReviewCount: '130',
      address: '07 Trần Quang Diệu, Xuân Hương – Đà Lạt, Lâm Đồng, Vietnam',
      subRatings: [
        SubRating('Đồ ăn', 5),
        SubRating('Giá cả', 5),
        SubRating('Không gian', 5),
      ],
      images: ['$img/forest.jpg', '$img/forest.jpg'],
      likes: 3,
      comments: 0,
    ),
    FeedPost(
      author: 'alexanartist',
      authorAvatarColor: Color(0xFF22A06B),
      time: '4 thg 12, 2026 17:40',
      placeName: 'Lễ hội Đèn lồng Quốc tế Hội An 2026',
      address: 'Quảng trường sông Hoài, Phường Hội An, Đà Nẵng',
      subRatings: [],
      images: ['$img/lantern.jpg'],
      likes: 3,
      comments: 0,
    ),
    FeedPost(
      author: 'Maya',
      authorAvatarColor: Color(0xFFE5484D),
      time: '4 thg 12, 2026 17:20',
      placeName: 'Quán Bò Tơ Ông Minh',
      placeRating: 4.6,
      placeReviewCount: '2.913',
      address: '49 Lê Hồng Phong, Xuân Hương – Đà Lạt, Lâm Đồng, Vietnam',
      reviewText:
          'Giá ổn so với chất lượng, thịt bò mềm mọng, nhân viên có hỗ trợ nướng giúp, có ghế ngồi cho bé, recommend mn thử món Bò tơ ông Minh nha',
      subRatings: [
        SubRating('Đồ ăn', 5),
        SubRating('Giá cả', 4),
        SubRating('Không gian', 4),
        SubRating('Dịch vụ', 5),
      ],
      images: ['$img/beef.jpg', '$img/beef.jpg'],
      likes: 3,
      comments: 0,
    ),
    FeedPost(
      author: 'kimdidau',
      authorAvatarColor: Color(0xFF10A3FE),
      time: 'đã chia sẻ chuyến đi • 21/06/2026',
      placeName: 'Huế 3N2D 2026',
      address: 'Huế',
      subRatings: [],
      images: ['$img/hue_aerial.jpg', '$img/field.jpg'],
      likes: 19,
      comments: 5,
      sharedTrip: SharedTrip(
        title: 'Huế 3N2D 2026',
        city: 'Huế',
        days: 3,
        stops: 27,
        people: 12,
        description: 'chuyến đi team building vui vẻ',
        image: '$img/hue_aerial.jpg',
      ),
    ),
    FeedPost(
      author: 'Nghia0183',
      authorAvatarColor: Color(0xFF8B5CF6),
      time: 'đã chia sẻ chuyến đi • 01/12/2026',
      placeName: 'Quảng Trị',
      address: 'Quảng Trị',
      subRatings: [],
      images: ['$img/field.jpg'],
      likes: 0,
      comments: 0,
      sharedTrip: SharedTrip(
        title: 'Quảng Trị',
        city: 'Quảng Trị',
        days: 4,
        stops: 29,
        people: 1,
        description: '',
        image: '$img/field.jpg',
      ),
    ),
    FeedPost(
      author: 'Nhu Ngoc Nguyen',
      authorAvatarColor: Color(0xFF8B5CF6),
      time: '4 thg 12, 2026 18:31',
      placeName: 'Lẩu Gà Ớt Hiểm ORIN',
      address: 'Phường Lâm Viên – Đà Lạt, Lâm Đồng',
      subRatings: [
        SubRating('Đồ ăn', 5),
        SubRating('Giá cả', 5),
        SubRating('Không gian', 5),
        SubRating('Dịch vụ', 5),
      ],
      images: ['$img/hotpot.jpg'],
      likes: 2,
      comments: 0,
    ),
  ];

  // ---- Trip detail: Huế 3N2D 2026 (phone_04 / 05 / 06) ----
  static const String tripTitle = 'Huế 3N2D 2026';
  static const String tripDates = '13.11 → 15.11.2026';
  static const int tripDays = 3;
  static const int tripStops = 27;
  static const int tripPeople = 12;
  static const String tripPerPerson = '822 N đ';
  static const String tripAuthor = 'kimdidau';
  static const String tripAuthorNote = 'cùng 11 người · đăng 21 th...';
  static const int tripLikes = 19;
  static const int tripComments = 5;
  static const int tripUses = 17;
  static const int tripViews = 2036;
  static const String tripDescription = 'chuyến đi team building vui vẻ';

  // 27 ĐIỂM ĐẾN category counts (phone_04)
  static const Map<String, int> tripStopCategories = {
    'Nhà hàng': 11,
    'Điểm tham quan': 5,
    'Tâm linh': 4,
    'Thiên nhiên': 2,
    'Mua sắm': 2,
    'Phương tiện': 1,
    'Khách sạn': 1,
    'Giải trí': 1,
  };

  // Budget (phone_05)
  static const String budgetTotal = '9,87 Tr đ';
  static const String budgetPerPerson = '822.342 VND / người';
  static const List<(String, String, Color)> budgetSplit = [
    ('Ăn uống', '2,68 Tr đ', AppColors.catFood),
    ('Di chuyển', '158 N đ', AppColors.catTransport),
    ('Hoạt động', '2,9 Tr đ', AppColors.catActivity),
    ('Khác', '4,13 Tr đ', AppColors.catOther),
  ];
  static const String day1Label = 'NGÀY 1 · TH 6 13.11';
  static const String day1Meta = '11 điểm · 05:30 – 22:30';
  static const String day1Total = '4,29 Tr đ';

  // Itinerary compact Day 1 (phone_06)
  static const List<TripStop> day1Stops = [
    TripStop(
      time: '05:30',
      name: 'Cảng hàng không Quốc tế...',
      address: 'Cảng hàng không Quốc tế Nội Bài ...',
      category: 'transport',
      price: '200 N đ',
    ),
    TripStop(
      time: '08:30',
      name: 'Quán Hương - Bèo ...',
      address: '31/177 Phan Đình Phùng, Thu...',
      category: 'food',
      price: '285 N đ',
    ),
    TripStop(
      time: '09:00',
      name: 'Cung An Định',
      address: '179 Phan Đình Phùng, Thuận ...',
      category: 'landmark',
      price: '420 N đ',
    ),
    TripStop(
      time: '10:00',
      name: 'Lăng vua Tự Đức - ...',
      address: 'Tổ dân phố Thượng Ba, quậ...',
      category: 'temple',
      price: '1,13 Tr đ',
    ),
    TripStop(
      time: '11:00',
      name: 'Làng hương Thủy Xuân',
      address: '62 Huyền Trân Công Chúa, Thủy Xuân...',
      category: 'temple',
    ),
    TripStop(
      time: '12:00',
      name: 'Cơm niêu Chạn',
      address: '1 Nguyễn Thái Học, Thuận ...',
      category: 'food',
      price: '1,09 Tr đ',
    ),
    TripStop(
      time: '14:00',
      name: 'Meliá Vinpearl Hue',
      address: 'Meliá Vinpearl Hue, Hùng Vươ...',
      category: 'stay',
      price: '57 N đ',
    ),
    TripStop(
      time: '17:00',
      name: 'Thiên Mụ Pagoda',
      address: 'Kim Long, Huế, Vietnam',
      category: 'temple',
      price: '364 N đ',
    ),
    TripStop(
      time: '19:00',
      name: 'Ốc triều thủy',
      address: 'Ốc triều thủy, 23/19 Đặng Vă...',
      category: 'food',
      price: '671 N đ',
    ),
    TripStop(
      time: '21:26',
      name: 'Chè Hẻm',
      address: '1 kiệt, 29 Hùng Vương, Thuận Hóa, Hu...',
      category: 'food',
    ),
  ];

  // ---- Leaderboard (phone_08) ----
  static const List<LeaderboardEntry> leaderboard = [
    LeaderboardEntry(
      rank: 1,
      name: 'Matchaa',
      checkins: 31,
      avatarColor: Color(0xFFE5484D),
    ),
    LeaderboardEntry(
      rank: 2,
      name: 'Linsie',
      checkins: 6,
      avatarColor: Color(0xFF8B5CF6),
    ),
    LeaderboardEntry(
      rank: 3,
      name: 'Nhu Ngoc Nguyen',
      checkins: 4,
      avatarColor: Color(0xFF22A06B),
    ),
  ];

  // ---- Chat (phone_11) ----
  static const List<ChatThread> chatThreads = [
    ChatThread(
      name: 'Pengoo',
      preview: 'Chào bạn, mình là Pengoo 🐧 — bạn đồng hành...',
      day: 'Th 6',
      isPengoo: true,
    ),
  ];
  static const List<String> chatTabs = [
    'Tất cả',
    'Chưa đọc',
    'Nhóm',
    'Tin nhắn',
    'Đặt chỗ',
  ];

  // ---- Create itinerary step 1 (phone_15) ----
  static const List<Destination> destinations = [
    Destination(name: 'Hà Nội', country: 'Việt Nam', image: '$img/thumb_lake.jpg'),
    Destination(name: 'Sài Gòn', country: 'Việt Nam', image: '$img/thumb_cathedral.jpg'),
    Destination(name: 'Huế', country: 'Việt Nam', image: '$img/thumb_mausoleum.jpg'),
    Destination(name: 'Đà Nẵng', country: 'Việt Nam', image: '$img/thumb_beach.jpg'),
    Destination(name: 'Hội An', country: 'Việt Nam', image: '$img/thumb_lantern.jpg'),
    Destination(name: 'Hà Giang', country: 'Việt Nam', image: '$img/thumb_mountain.jpg'),
    Destination(name: 'Cao Bằng', country: 'Việt Nam', image: '$img/thumb_field.jpg'),
    Destination(name: 'Hoàng Su Phì', country: 'Việt Nam', image: '$img/thumb_field.jpg'),
    Destination(name: 'Y Tý', country: 'Việt Nam', image: '$img/thumb_mountain.jpg'),
  ];

  // ---- Expense categories (phone_14) ----
  static const List<ExpenseCategory> expenseCategories = [
    ExpenseCategory(label: 'Ăn uống', icon: Icons.restaurant, color: AppColors.catFood),
    ExpenseCategory(label: 'Di chuyển', icon: Icons.directions_car, color: AppColors.catTransport),
    ExpenseCategory(label: 'Lưu trú', icon: Icons.bed, color: AppColors.catStay),
    ExpenseCategory(label: 'Hoạt động', icon: Icons.confirmation_number, color: AppColors.catActivity),
    ExpenseCategory(label: 'Mua sắm', icon: Icons.shopping_bag, color: AppColors.catShopping),
    ExpenseCategory(label: 'Khác', icon: Icons.receipt_long, color: AppColors.catOther),
  ];

  // ---- Profile (Play Store Hình 13.3) ----
  static const String profileName = 'quyen nguyen';
  static const String profileHandle = '@quyentv';
  static const bool profileIsPro = true;
  static const int profileTrips = 8;
  static const int profileCheckins = 37;
  static const int profileSaved = 29;
  static const int profileFollowers = 8;
  static const int profileFollowing = 23;
  static const int profileLikes = 76;
  static const String profileProvinces = '18/34 provinces';

  // ---- Feed filter chips (phone_01 / 03 / 08) ----
  static const List<String> feedFilters = [
    'Chuyến đi',
    'Nhà hàng',
    'Đồ uống',
    'Tham quan',
    'Lưu trú',
  ];
  static const List<String> mapFilters = [
    'Đề xuất',
    'Bạn bè',
    'Sự kiện',
    'Tham quan',
  ];

  // ================= BATCH 2 (spec §14.8) =================

  // ---- Profile user (phone_16) ----
  static const String myName = 'Tùng Công (Grunt)';
  static const String myHandle = '@tungnguyen1562006';
  static const int myStars = 0;
  static const String myBio =
      'Thêm vài dòng giới thiệu và liên kết mạng xã hội để mọi người biết thêm về bạn.';

  // ---- My trip: Hanoi (phone_19) ----
  static const String myTripTitle = 'Hanoi';
  static const String myTripDates = '10/12 – 24/12/2026';
  static const int myTripPeople = 1;
  static const int myTripActivities = 0;
  static const List<String> myTripTabs = ['Lịch trình', 'Chi tiêu', 'Kỷ niệm', 'Ghi chú'];
  static const List<String> myTripDayChips = [
    '10 thg 12',
    '11 thg 12',
    '12 thg 12',
    '13 thg 12',
  ];

  // "Mọi người hay đến" (phone_19)
  static const List<NearbyPlace> nearbyPopular = [
    NearbyPlace(
      name: 'Hoan Kiem Lake',
      rating: 4.7,
      reviewCount: '12.641',
      distance: '193 m',
      address: 'Hoan Kiem, Ha Noi, Vietnam',
      image: '$img/lake.jpg',
    ),
    NearbyPlace(
      name: "St. Joseph's Cathedral",
      rating: 4.6,
      reviewCount: '7.586',
      distance: '554 m',
      address: '1 P. Nhà Thờ, Phường, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      image: '$img/cathedral.jpg',
    ),
  ];

  // ---- Create itinerary: budget quick chips (phone_18) ----
  static const List<String> budgetQuickChips = [
    '1.000.000 VND',
    '3.000.000 VND',
    '5.000.000 VND',
    '10.000.000 VND',
    '20.000.000 VND',
  ];

  // ---- Place detail: Hoan Kiem Lake (phone_23/24/25) ----
  static const String placeDetailName = 'Hoan Kiem Lake';
  static const String placeDetailOriginalName = 'Hồ Hoàn Kiếm';
  static const String placeDetailAddress = 'Hoan Kiem, Ha Noi, Vietnam';
  static const double placeDetailRating = 4.7;
  static const String placeDetailReviewCount = '12.641';
  static const String placeDetailCategory = 'Thiên nhiên';
  static const int placeDetailItineraryCount = 154;
  static const String placeDetailDescription =
      'In 1428, with the Ming army driven out, Emperor Lê Lợi went boating on the lake, then still called Lục Thủy, the Green Water. A golden turtle rose to the surface: the Turtle God, asking on the Dragon King\'s behalf for the magic sword that had won the war. Lê Lợi gave it back, and the lake became Hoàn Kiếm, the Lake of the Returned Sword. The legend once had a living body. For centuries giant softshell turtles lived here, called Cụ Rùa, great-grandfather turtle, by Hanoians, who took every sighting as a good omen.';
  static const List<String> placeDetailGallery = [
    '$img/lake.jpg',
    '$img/forest.jpg',
    '$img/lake.jpg',
  ];

  static const List<TourActivity> placeDetailTours = [
    TourActivity(
      name: 'Thang Long Water Puppet Show Ticket in Hanoi',
      price: '119.802 VND',
      rating: 4.5,
      reviewCount: '3.300',
      image: '$img/puppet.jpg',
    ),
    TourActivity(
      name: 'Hanoi Sightseeing Double-Decker Bus Ticket',
      price: '135.600 VND',
      rating: 4.3,
      reviewCount: '2.500',
      image: '$img/cathedral.jpg',
    ),
  ];

  static const List<PlaceReview> placeDetailReviews = [
    PlaceReview(
      author: 'quyen nguyen',
      authorAvatarColor: Color(0xFF8B5CF6),
      time: '3 thg 12, 2026 20:42',
      placeName: 'Hoan Kiem Lake',
      rating: 4.7,
      reviewCount: '12.641',
      text: 'Ngỡ như mùa Thu Hà Nội về lần nữa',
      subRatings: [SubRating('Không gian', 5)],
      likes: 0,
      comments: 0,
      images: ['$img/lake.jpg', '$img/lake.jpg', '$img/lake.jpg'],
    ),
    PlaceReview(
      author: 'kimdidau',
      authorAvatarColor: Color(0xFF22A06B),
      time: '3 thg 12, 2026 17:20',
      placeName: 'Hoan Kiem Lake',
      rating: 4.7,
      reviewCount: '12.641',
      text: 'Hồ Gươm mùa thu bảy giờ mới đến sao',
      subRatings: [],
      likes: 5,
      comments: 0,
      images: ['$img/lake.jpg', '$img/lake.jpg', '$img/lake.jpg'],
    ),
  ];

  // ---- Camera filter tabs/chips (phone_20) ----
  static const List<String> cameraFilterTabs = ['Du lịch', 'Màu máy', 'Film', 'Đen trắng'];
  static const List<String> cameraFilterChips = ['Gốc', 'Biển', 'Đà Lạt', 'Phố cổ'];

  // ---- Friends tab filters (phone_08 — same chip set as feed) ----
  static const List<String> friendsFilters = [
    'Chuyến đi',
    'Nhà hàng',
    'Đồ uống',
    'Tham quan',
    'Lưu trú',
  ];

  // ---- Settings quick card (phone_12) ----
  static const List<(IconData, String)> settingsQuick = [
    (Icons.account_balance_wallet_outlined, 'Ví'),
    (Icons.notifications_outlined, 'Thông báo'),
    (Icons.star, '0'),
    (Icons.auto_awesome, '500'),
  ];

  // ---- Settings option rows (phone_12): (label, trailing, subtitle) ----
  // trailing: 'Tiếng Việt'/'VND'/'Việt Nam' = dropdown value; 'toggle' = black switch;
  // 'theme' = light/dark pill; 'chevron' = ›.
  static const List<(String, String?, String?)> settingsOptions = [
    ('Ngôn ngữ', 'Tiếng Việt', null),
    ('Tự động dịch bài viết', 'toggle', null),
    ('Tiền tệ', 'VND', null),
    ('Quốc gia của bạn', 'Việt Nam', null),
    ('Nhập mã giới thiệu', null, 'Bạn còn 3 ngày để nhập mã giới thiệu'),
    ('Giao diện', 'theme', null),
    ('Nâng cao', 'chevron', null),
  ];
  static const List<String> settingsActivity = [
    'Đóng góp địa điểm',
    'Đóng góp của tôi',
    'Lời mời',
    'Yêu cầu',
  ];

  // ---- Notifications (phone_26) ----
  static const List<String> notificationTabs = ['Tất cả', 'Lời mời', 'Yêu cầu'];
  static const String notificationPromoTitle = 'Đừng bỏ lỡ cuộc vui nào! 🎉';
  static const String notificationPromoBody =
      'Bật thông báo để biết ngay khi bạn bè thả tim, nhắn tin hay rủ bạn lên đường.';
}
