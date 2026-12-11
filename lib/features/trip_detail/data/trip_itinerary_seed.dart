import '../../../shared/widgets/app_images.dart';
import 'trip_models.dart';

/// Dữ liệu mẫu cho chuyến đi: lịch trình gợi ý theo thành phố (dùng khi
/// tạo chuyến mới) và các chuyến công khai của người khác (hiện trên
/// Feed, không nằm trong danh sách "chuyến của tôi").

/// Một điểm dừng gợi ý: tên địa điểm/quán thật, nhóm và chi phí ước tính.
class _Stop {
  const _Stop(this.title, this.category, this.costVnd, this.distanceKm);

  final String title;
  final String category;
  final int costVnd;
  final double distanceKm;
}

/// Gợi ý theo 4 khung giờ trong ngày: sáng tham quan, cuối buổi sáng
/// tham quan/cà phê, chiều tham quan/mua sắm, tối nhà hàng/ăn đêm.
/// Mỗi khung có vài lựa chọn để các ngày không lặp lại y hệt nhau.
class _CityGuide {
  const _CityGuide({
    required this.morning,
    required this.lateMorning,
    required this.afternoon,
    required this.evening,
  });

  final List<_Stop> morning;
  final List<_Stop> lateMorning;
  final List<_Stop> afternoon;
  final List<_Stop> evening;
}

const _guides = <String, _CityGuide>{
  'hà nội': _CityGuide(
    morning: [
      _Stop('Hồ Hoàn Kiếm & Đền Ngọc Sơn', 'Tham quan', 50000, 0.5),
      _Stop('Văn Miếu – Quốc Tử Giám', 'Tham quan', 70000, 2.5),
      _Stop(
        'Quảng trường Ba Đình & Lăng Chủ tịch Hồ Chí Minh',
        'Tham quan',
        0,
        3.0,
      ),
    ],
    lateMorning: [
      _Stop('Cà phê trứng Giảng', 'Cà phê', 45000, 0.6),
      _Stop('Bún chả Hương Liên', 'Nhà hàng', 80000, 1.8),
      _Stop('Cộng Cà Phê Nhà Thờ', 'Cà phê', 55000, 0.4),
    ],
    afternoon: [
      _Stop('Phố cổ Hà Nội & chợ Đồng Xuân', 'Mua sắm', 200000, 1.0),
      _Stop('Nhà thờ Lớn Hà Nội', 'Tham quan', 0, 0.4),
      _Stop('Bảo tàng Lịch sử Quốc gia', 'Tham quan', 40000, 1.2),
    ],
    evening: [
      _Stop('Phố Tạ Hiện ăn đêm', 'Nhà hàng', 180000, 0.8),
      _Stop('Chả cá Thăng Long', 'Nhà hàng', 220000, 0.7),
      _Stop('Lẩu riêu cua phố cổ', 'Nhà hàng', 250000, 1.1),
    ],
  ),
  'huế': _CityGuide(
    morning: [
      _Stop('Đại Nội Huế', 'Tham quan', 200000, 1.8),
      _Stop('Lăng vua Tự Đức', 'Tham quan', 150000, 4.5),
      _Stop('Chùa Thiên Mụ', 'Tham quan', 0, 4.2),
    ],
    lateMorning: [
      _Stop('Quán Hương – Bèo Nậm Lọc', 'Nhà hàng', 60000, 1.4),
      _Stop('Cà phê muối Huế', 'Cà phê', 35000, 1.0),
      _Stop('Bún bò Huế Bà Tuyết', 'Nhà hàng', 55000, 1.6),
    ],
    afternoon: [
      _Stop('Chợ Đông Ba mua quà', 'Mua sắm', 250000, 1.1),
      _Stop('Cung An Định', 'Tham quan', 50000, 0.9),
      _Stop(
        'Cầu Trường Tiền & phố đi bộ Nguyễn Đình Chiều',
        'Tham quan',
        0,
        0.8,
      ),
    ],
    evening: [
      _Stop('Cơm niêu Chạn', 'Nhà hàng', 160000, 2.0),
      _Stop('Bánh khoái Lạc Thiện', 'Nhà hàng', 90000, 1.3),
      _Stop('Phố Tây Phạm Ngũ Lão ăn đêm', 'Nhà hàng', 170000, 0.6),
    ],
  ),
  'đà lạt': _CityGuide(
    morning: [
      _Stop('Đồi chè Cầu Đất săn mây', 'Tham quan', 100000, 24.0),
      _Stop('Hồ Xuân Hương dạo quanh hồ', 'Tham quan', 0, 0.5),
      _Stop('Dinh Bảo Đại', 'Tham quan', 60000, 2.0),
    ],
    lateMorning: [
      _Stop('Cà phê Túi Mơ To ngắm thung lũng', 'Cà phê', 65000, 3.5),
      _Stop('Bánh căn Nhà Chung', 'Nhà hàng', 50000, 0.7),
      _Stop('Cà phê vợt Phan Bội Châu', 'Cà phê', 30000, 0.9),
    ],
    afternoon: [
      _Stop('Chợ Đà Lạt & Quảng trường Lâm Viên', 'Mua sắm', 200000, 0.6),
      _Stop('Ga Đà Lạt', 'Tham quan', 50000, 1.5),
      _Stop('Vườn hoa thành phố Đà Lạt', 'Tham quan', 70000, 1.2),
    ],
    evening: [
      _Stop('Lẩu gà lá é Tao Ngộ', 'Nhà hàng', 180000, 1.0),
      _Stop('Chợ đêm Đà Lạt ăn vặt', 'Nhà hàng', 120000, 0.5),
      _Stop('Bánh tráng nướng chợ đêm', 'Nhà hàng', 40000, 0.5),
    ],
  ),
  'đà nẵng': _CityGuide(
    morning: [
      _Stop('Bãi biển Mỹ Khê', 'Tham quan', 0, 2.0),
      _Stop('Bán đảo Sơn Trà & Chùa Linh Ứng', 'Tham quan', 0, 10.0),
      _Stop('Ngũ Hành Sơn', 'Tham quan', 40000, 8.0),
    ],
    lateMorning: [
      _Stop('Mì Quảng Bà Mua', 'Nhà hàng', 60000, 1.5),
      _Stop('Bánh tráng cuốn thịt heo Trần', 'Nhà hàng', 90000, 2.2),
      _Stop('Cà phê ven sông Hàn', 'Cà phê', 50000, 1.0),
    ],
    afternoon: [
      _Stop('Cầu Rồng & cầu Tình Yêu', 'Tham quan', 0, 1.2),
      _Stop('Chợ Hàn mua đặc sản', 'Mua sắm', 200000, 1.4),
      _Stop('Bảo tàng Điêu khắc Chăm', 'Tham quan', 60000, 1.6),
    ],
    evening: [
      _Stop('Hải sản Bé Mặn', 'Nhà hàng', 300000, 3.0),
      _Stop('Chợ đêm Sơn Trà', 'Nhà hàng', 130000, 2.5),
      _Stop('Bánh xèo Bà Dưỡng', 'Nhà hàng', 80000, 1.8),
    ],
  ),
  'hội an': _CityGuide(
    morning: [
      _Stop('Phố cổ Hội An & Chùa Cầu', 'Tham quan', 120000, 0.3),
      _Stop('Làng gốm Thanh Hà', 'Tham quan', 50000, 3.0),
      _Stop('Rừng dừa Bảy Mẫu', 'Tham quan', 150000, 4.0),
    ],
    lateMorning: [
      _Stop('Cao lầu Thanh', 'Nhà hàng', 50000, 0.4),
      _Stop('Cà phê Faifo ngắm phố cổ', 'Cà phê', 60000, 0.3),
      _Stop('Bánh mì Phượng', 'Nhà hàng', 35000, 0.6),
    ],
    afternoon: [
      _Stop('Chợ Hội An', 'Mua sắm', 180000, 0.5),
      _Stop('Làng rau Trà Quế', 'Tham quan', 80000, 3.5),
      _Stop('Biển An Bàng', 'Tham quan', 0, 4.5),
    ],
    evening: [
      _Stop('Thả đèn hoa đăng sông Hoài', 'Tham quan', 50000, 0.4),
      _Stop('Cơm gà Bà Buội', 'Nhà hàng', 60000, 0.5),
      _Stop('Chợ đêm Nguyễn Hoàng', 'Nhà hàng', 110000, 0.6),
    ],
  ),
  'sa pa': _CityGuide(
    morning: [
      _Stop('Săn mây đèo Ô Quy Hồ', 'Tham quan', 100000, 12.0),
      _Stop('Bản Cát Cát', 'Tham quan', 150000, 2.5),
      _Stop('Cáp treo Fansipan', 'Tham quan', 800000, 3.0),
    ],
    lateMorning: [
      _Stop('Cà phê ngắm thung lũng Mường Hoa', 'Cà phê', 60000, 1.0),
      _Stop('Bánh hạt dẻ chợ Sa Pa', 'Nhà hàng', 40000, 0.5),
      _Stop('Thắng cố A Quỳnh', 'Nhà hàng', 120000, 0.8),
    ],
    afternoon: [
      _Stop('Chợ Sa Pa mua đồ thổ cẩm', 'Mua sắm', 200000, 0.5),
      _Stop('Nhà thờ đá Sa Pa', 'Tham quan', 0, 0.3),
      _Stop('Trekking thung lũng Mường Hoa', 'Hoạt động', 350000, 8.0),
    ],
    evening: [
      _Stop('Lẩu cá tầm Sa Pa', 'Nhà hàng', 280000, 0.7),
      _Stop('Đồ nướng phố Cầu Mây', 'Nhà hàng', 150000, 0.4),
      _Stop('Chợ đêm Sa Pa', 'Nhà hàng', 100000, 0.6),
    ],
  ),
  'quảng trị': _CityGuide(
    morning: [
      _Stop('Thành cổ Quảng Trị', 'Tham quan', 0, 15.0),
      _Stop('Địa đạo Vịnh Mốc', 'Tham quan', 50000, 35.0),
      _Stop('Cầu Hiền Lương & sông Bến Hải', 'Tham quan', 0, 30.0),
    ],
    lateMorning: [
      _Stop('Bún hến Mai Xá', 'Nhà hàng', 40000, 12.0),
      _Stop('Bánh ướt Phương Lang', 'Nhà hàng', 35000, 20.0),
      _Stop('Cà phê trung tâm Đông Hà', 'Cà phê', 30000, 0.5),
    ],
    afternoon: [
      _Stop('Biển Cửa Tùng', 'Tham quan', 0, 28.0),
      _Stop('Thánh địa La Vang', 'Tham quan', 0, 18.0),
      _Stop('Chợ Đông Hà mua đặc sản', 'Mua sắm', 150000, 0.8),
    ],
    evening: [
      _Stop('Hải sản Cửa Việt', 'Nhà hàng', 260000, 15.0),
      _Stop('Cháo bột vịt Đông Hà', 'Nhà hàng', 45000, 1.0),
      _Stop('Quán ăn đêm Đông Hà', 'Nhà hàng', 120000, 0.9),
    ],
  ),
  'hạ long': _CityGuide(
    morning: [
      _Stop('Du thuyền vịnh Hạ Long', 'Tham quan', 550000, 2.0),
      _Stop('Hang Sửng Sốt', 'Tham quan', 0, 14.0),
      _Stop('Đảo Ti Tốp ngắm vịnh', 'Tham quan', 0, 12.0),
    ],
    lateMorning: [
      _Stop('Bún bề bề Hạ Long', 'Nhà hàng', 60000, 1.5),
      _Stop('Chả mực chợ Hạ Long', 'Nhà hàng', 90000, 2.0),
      _Stop('Cà phê view vịnh Bãi Cháy', 'Cà phê', 55000, 1.0),
    ],
    afternoon: [
      _Stop('Bảo tàng Quảng Ninh', 'Tham quan', 40000, 6.0),
      _Stop('Cáp treo Nữ hoàng & đồi Mặt Trời', 'Tham quan', 350000, 2.5),
      _Stop('Chợ đêm Hạ Long', 'Mua sắm', 180000, 1.8),
    ],
    evening: [
      _Stop('Hải sản Hồng Hạnh', 'Nhà hàng', 320000, 2.2),
      _Stop('Sữa chua trân châu Hạ Long', 'Nhà hàng', 35000, 1.2),
      _Stop('Phố đi bộ Bãi Cháy ăn đêm', 'Nhà hàng', 150000, 1.0),
    ],
  ),
  'ninh bình': _CityGuide(
    morning: [
      _Stop('Thuyền Tràng An', 'Tham quan', 250000, 7.0),
      _Stop('Tam Cốc – Bích Động', 'Tham quan', 150000, 9.0),
      _Stop('Chùa Bái Đính', 'Tham quan', 0, 15.0),
    ],
    lateMorning: [
      _Stop('Cơm cháy Ninh Bình', 'Nhà hàng', 70000, 1.0),
      _Stop('Cà phê phố cổ Hoa Lư', 'Cà phê', 45000, 0.8),
      _Stop('Bún mọc Ninh Bình', 'Nhà hàng', 40000, 1.2),
    ],
    afternoon: [
      _Stop('Hang Múa ngắm Tam Cốc', 'Tham quan', 100000, 6.0),
      _Stop('Cố đô Hoa Lư', 'Tham quan', 20000, 10.0),
      _Stop('Đầm Vân Long', 'Tham quan', 100000, 14.0),
    ],
    evening: [
      _Stop('Phố cổ Hoa Lư ăn đêm', 'Nhà hàng', 130000, 0.8),
      _Stop('Lẩu dê Ninh Bình', 'Nhà hàng', 240000, 1.5),
      _Stop('Chợ đêm Ninh Bình', 'Nhà hàng', 90000, 1.0),
    ],
  ),
};

/// Tìm gợi ý theo tên điểm đến (chứa tên thành phố là khớp, vd
/// "Đà Lạt, Lâm Đồng"). "Quảng Ninh" dùng chung gợi ý Hạ Long,
/// "Sapa" viết liền cũng khớp Sa Pa.
_CityGuide? _guideFor(String destination) {
  final name = destination.toLowerCase();
  if (name.contains('quảng ninh')) return _guides['hạ long'];
  if (name.contains('sapa')) return _guides['sa pa'];
  for (final entry in _guides.entries) {
    if (name.contains(entry.key)) return entry.value;
  }
  return null;
}

/// Ảnh bìa theo điểm đến, chỉ dùng asset có sẵn trong [AppImages].
String coverImageForDestination(String destination) {
  final name = destination.toLowerCase();
  if (name.contains('hội an')) return AppImages.hoiAnLanterns;
  if (name.contains('sa pa') || name.contains('sapa')) {
    return AppImages.saPaTerraces;
  }
  if (name.contains('đà nẵng')) return AppImages.daNangBeach;
  if (name.contains('đà lạt')) return AppImages.mountainClouds;
  if (name.contains('huế')) return AppImages.hueTemple;
  if (name.contains('hà nội')) return AppImages.hanoiLake;
  if (name.contains('hạ long') || name.contains('quảng ninh')) {
    return AppImages.halong;
  }
  if (name.contains('ninh bình')) return AppImages.ninhBinh;
  if (name.contains('quảng trị')) return AppImages.friendsSea;
  return AppImages.travelPlan;
}

/// Sinh lịch trình từng ngày: mỗi ngày 4 hoạt động theo khung giờ
/// 08:00 / 10:30 / 15:00 / 19:00. Nhiều điểm đến thì chia ngày luân
/// phiên theo điểm đến; thành phố chưa có gợi ý sẵn thì dùng hoạt động
/// cụ thể theo tên thành phố (chợ, phố đi bộ, đặc sản...) thay đổi
/// theo ngày, không lặp một dòng chung chung.
List<TripActivity> generateTripItinerary({
  required String idPrefix,
  required List<String> destinations,
  required int dayCount,
}) {
  final days = dayCount < 1 ? 1 : dayCount;
  final dests = destinations.where((d) => d.trim().isNotEmpty).toList();
  final effective = dests.isEmpty ? const ['Việt Nam'] : dests;
  // Đếm số ngày đã ở mỗi điểm đến để xoay lựa chọn, tránh lặp điểm.
  final visitCount = <String, int>{};
  final activities = <TripActivity>[];
  const times = ['08:00', '10:30', '15:00', '19:00'];

  for (var day = 1; day <= days; day++) {
    final dest = effective[(day - 1) % effective.length];
    final visit = visitCount[dest] ?? 0;
    visitCount[dest] = visit + 1;
    final guide = _guideFor(dest);
    final slots = guide != null
        ? [guide.morning, guide.lateMorning, guide.afternoon, guide.evening]
        : _fallbackSlots(dest);
    for (var slot = 0; slot < times.length; slot++) {
      final options = slots[slot];
      final stop = options[visit % options.length];
      activities.add(
        TripActivity(
          id: '${idPrefix}_d${day}_s${slot + 1}',
          dayIndex: day,
          time: times[slot],
          title: stop.title,
          category: stop.category,
          costVnd: stop.costVnd,
          distanceKm: stop.distanceKm,
        ),
      );
    }
  }
  return activities;
}

/// Gợi ý cho thành phố chưa có trong [_guides]: vẫn cụ thể theo tên
/// thành phố và khác nhau giữa các ngày.
List<List<_Stop>> _fallbackSlots(String city) {
  final name = city.trim();
  return [
    [
      _Stop('Chợ $name buổi sáng', 'Tham quan', 50000, 1.0),
      _Stop('Điểm ngắm cảnh nổi bật ở $name', 'Tham quan', 60000, 3.0),
      _Stop('Di tích & bảo tàng $name', 'Tham quan', 40000, 2.0),
    ],
    [
      _Stop('Quán cà phê được yêu thích ở $name', 'Cà phê', 45000, 0.8),
      _Stop('Đặc sản $name cho bữa trưa', 'Nhà hàng', 90000, 1.2),
      _Stop('Khu phố cũ của $name', 'Tham quan', 0, 1.5),
    ],
    [
      _Stop('Phố đi bộ $name', 'Tham quan', 0, 0.6),
      _Stop('Chợ $name mua quà đặc sản', 'Mua sắm', 180000, 1.0),
      _Stop('Công viên trung tâm $name', 'Tham quan', 0, 1.4),
    ],
    [
      _Stop('Quán ăn đêm nổi tiếng ở $name', 'Nhà hàng', 140000, 1.1),
      _Stop('Chợ đêm $name', 'Nhà hàng', 110000, 0.9),
      _Stop('Đặc sản $name buổi tối', 'Nhà hàng', 130000, 1.3),
    ],
  ];
}

/// Id các chuyến công khai mẫu — không hiện trong "chuyến của tôi",
/// chỉ mở qua Feed / màn chuyến chia sẻ.
const publicSeedTripIds = {
  'trip_dalat_2026',
  'trip_quangtri_2026',
  'trip_hanoi_foodtour_2026',
};

/// Chuyến công khai của người khác để thẻ Feed mở ra có dữ liệu thật:
/// Đà Lạt săn mây, Quảng Trị và Hà Nội foodtour.
List<Trip> publicSeedTrips() => [
  Trip(
    id: 'trip_dalat_2026',
    title: 'Đà Lạt 2N1Đ săn mây',
    dateRangeLabel: '28.11 → 29.11.2026',
    startDate: DateTime(2026, 11, 28),
    endDate: DateTime(2026, 11, 29),
    destinations: const ['Đà Lạt'],
    dayCount: 2,
    budgetLimitVnd: 6000000,
    inviteCode: 'DALAT2026',
    activities: generateTripItinerary(
      idPrefix: 'dalat',
      destinations: const ['Đà Lạt'],
      dayCount: 2,
    ),
    expenses: const [
      TripExpense(
        id: 'e_dl1',
        title: 'Homestay đồi thông 1 đêm',
        category: 'Lưu trú',
        amountVnd: 1200000,
        paidBy: 'Matchaa',
        dateLabel: '28/11/2026',
        splitWith: ['Matchaa', 'Nhu Ngoc Nguyen', 'Maya', 'Linsie'],
      ),
      TripExpense(
        id: 'e_dl2',
        title: 'Thuê 2 xe máy 2 ngày',
        category: 'Di chuyển',
        amountVnd: 300000,
        paidBy: 'Maya',
        dateLabel: '28/11/2026',
        splitWith: ['Matchaa', 'Nhu Ngoc Nguyen', 'Maya', 'Linsie'],
      ),
      TripExpense(
        id: 'e_dl3',
        title: 'Ăn uống chợ đêm & lẩu gà lá é',
        category: 'Ăn uống',
        amountVnd: 860000,
        paidBy: 'Nhu Ngoc Nguyen',
        dateLabel: '28/11/2026',
        splitWith: ['Matchaa', 'Nhu Ngoc Nguyen', 'Maya', 'Linsie'],
      ),
      TripExpense(
        id: 'e_dl4',
        title: 'Vé tham quan & cà phê',
        category: 'Hoạt động',
        amountVnd: 540000,
        paidBy: 'Linsie',
        dateLabel: '29/11/2026',
        splitWith: ['Matchaa', 'Nhu Ngoc Nguyen', 'Maya', 'Linsie'],
      ),
    ],
    members: const [
      TripMember(
        id: 'm_dl1',
        name: 'Matchaa (Chủ trip)',
        role: 'owner',
        avatar: AppImages.man3,
      ),
      TripMember(
        id: 'm_dl2',
        name: 'Nhu Ngoc Nguyen',
        role: 'editor',
        avatar: AppImages.woman3,
      ),
      TripMember(
        id: 'm_dl3',
        name: 'Maya',
        role: 'editor',
        avatar: AppImages.woman1,
      ),
      TripMember(
        id: 'm_dl4',
        name: 'Linsie',
        role: 'viewer',
        avatar: AppImages.woman4,
      ),
    ],
    notes: const [
      TripNote(
        id: 'n_dl1',
        text: 'Dậy từ 5:30 đi Cầu Đất mới kịp săn mây',
        isTodo: true,
        done: true,
      ),
      TripNote(id: 'n_dl2', text: 'Đà Lạt tối lạnh, mang áo khoác dày'),
    ],
    memoryLabels: const ['Biển mây Cầu Đất', 'Chợ đêm Đà Lạt', 'Hồ Xuân Hương'],
    coverImage: AppImages.mountainClouds,
    galleryImages: const [
      AppImages.mountainClouds,
      AppImages.camping,
      AppImages.coffee,
    ],
  ),
  Trip(
    id: 'trip_quangtri_2026',
    title: 'Quảng Trị 4N3Đ',
    dateRangeLabel: '27.11 → 30.11.2026',
    startDate: DateTime(2026, 11, 27),
    endDate: DateTime(2026, 11, 30),
    destinations: const ['Quảng Trị'],
    dayCount: 4,
    budgetLimitVnd: 5000000,
    inviteCode: 'QTRI2026',
    activities: generateTripItinerary(
      idPrefix: 'qtri',
      destinations: const ['Quảng Trị'],
      dayCount: 4,
    ),
    expenses: const [
      TripExpense(
        id: 'e_qt1',
        title: 'Xăng xe & gửi xe 4 ngày',
        category: 'Di chuyển',
        amountVnd: 800000,
        paidBy: 'Nghia0183',
        dateLabel: '27/11/2026',
        splitWith: ['Nghia0183'],
      ),
      TripExpense(
        id: 'e_qt2',
        title: 'Khách sạn Đông Hà 3 đêm',
        category: 'Lưu trú',
        amountVnd: 1050000,
        paidBy: 'Nghia0183',
        dateLabel: '27/11/2026',
        splitWith: ['Nghia0183'],
      ),
      TripExpense(
        id: 'e_qt3',
        title: 'Ăn uống đặc sản Quảng Trị',
        category: 'Ăn uống',
        amountVnd: 920000,
        paidBy: 'Nghia0183',
        dateLabel: '29/11/2026',
        splitWith: ['Nghia0183'],
      ),
      TripExpense(
        id: 'e_qt4',
        title: 'Vé tham quan di tích',
        category: 'Hoạt động',
        amountVnd: 180000,
        paidBy: 'Nghia0183',
        dateLabel: '28/11/2026',
        splitWith: ['Nghia0183'],
      ),
    ],
    members: const [
      TripMember(
        id: 'm_qt1',
        name: 'Nghia0183 (Chủ trip)',
        role: 'owner',
        avatar: AppImages.man2,
      ),
    ],
    notes: const [
      TripNote(
        id: 'n_qt1',
        text: 'Địa đạo Vịnh Mốc đi sớm tránh nắng gắt',
        isTodo: true,
      ),
      TripNote(id: 'n_qt2', text: 'Biển Cửa Tùng chiều muộn đẹp nhất'),
    ],
    memoryLabels: const [
      'Thành cổ Quảng Trị',
      'Cầu Hiền Lương',
      'Biển Cửa Tùng',
    ],
    coverImage: AppImages.friendsSea,
    galleryImages: const [
      AppImages.friendsSea,
      AppImages.camping,
      AppImages.travelPlan,
    ],
  ),
  Trip(
    id: 'trip_hanoi_foodtour_2026',
    title: 'Hà Nội Foodtour 2N1Đ',
    dateRangeLabel: '19.12 → 20.12.2026',
    startDate: DateTime(2026, 12, 19),
    endDate: DateTime(2026, 12, 20),
    destinations: const ['Hà Nội'],
    dayCount: 2,
    budgetLimitVnd: 4500000,
    inviteCode: 'HNFOOD26',
    activities: generateTripItinerary(
      idPrefix: 'hnfood',
      destinations: const ['Hà Nội'],
      dayCount: 2,
    ),
    expenses: const [
      TripExpense(
        id: 'e_hn1',
        title: 'Phở & bún chả phố cổ',
        category: 'Ăn uống',
        amountVnd: 420000,
        paidBy: 'Linsie',
        dateLabel: '19/12/2026',
        splitWith: ['Linsie', 'Maya', 'Matchaa'],
      ),
      TripExpense(
        id: 'e_hn2',
        title: 'Cà phê trứng Giảng',
        category: 'Ăn uống',
        amountVnd: 180000,
        paidBy: 'Maya',
        dateLabel: '19/12/2026',
        splitWith: ['Linsie', 'Maya', 'Matchaa'],
      ),
      TripExpense(
        id: 'e_hn3',
        title: 'Lẩu riêu cua & ăn đêm Tạ Hiện',
        category: 'Ăn uống',
        amountVnd: 780000,
        paidBy: 'Matchaa',
        dateLabel: '19/12/2026',
        splitWith: ['Linsie', 'Maya', 'Matchaa'],
      ),
      TripExpense(
        id: 'e_hn4',
        title: 'Khách sạn phố cổ 1 đêm',
        category: 'Lưu trú',
        amountVnd: 1100000,
        paidBy: 'Linsie',
        dateLabel: '19/12/2026',
        splitWith: ['Linsie', 'Maya', 'Matchaa'],
      ),
    ],
    members: const [
      TripMember(
        id: 'm_hn1',
        name: 'Linsie (Chủ trip)',
        role: 'owner',
        avatar: AppImages.woman4,
      ),
      TripMember(
        id: 'm_hn2',
        name: 'Maya',
        role: 'editor',
        avatar: AppImages.woman1,
      ),
      TripMember(
        id: 'm_hn3',
        name: 'Matchaa',
        role: 'editor',
        avatar: AppImages.man3,
      ),
    ],
    notes: const [
      TripNote(
        id: 'n_hn1',
        text: 'Bún chả Hương Liên đi trước 11:30 tránh đông',
        isTodo: true,
      ),
      TripNote(id: 'n_hn2', text: 'Cà phê trứng Giảng ngồi tầng 2'),
    ],
    memoryLabels: const ['Phố cổ Hà Nội', 'Cà phê trứng Giảng', 'Hồ Hoàn Kiếm'],
    coverImage: AppImages.hanoiOld,
    galleryImages: const [
      AppImages.hanoiOld,
      AppImages.pho,
      AppImages.bunCha,
      AppImages.coffee,
    ],
  ),
];
