import '../../explore/data/explore_models.dart';
import '../../explore/data/mock_catalog.dart';
import '../data/trip_models.dart';

/// Sinh gợi ý lộ trình theo ngày từ dữ liệu mẫu trong [MockCatalog].
///
/// Logic thuần (không phụ thuộc widget) để test được trực tiếp:
/// - Mỗi ngày có 4 mốc cố định: Sáng 08:00 (địa điểm), Trưa 12:00
///   (quán ăn), Chiều 15:00 (địa điểm), Tối 19:00 (quán ăn, ưu tiên
///   quán có tag `Ăn đêm`).
/// - Chỉ lấy địa điểm/quán đúng thành phố đã chọn; không lặp lại một
///   mục trong cùng lộ trình chừng nào dữ liệu của thành phố còn đủ
///   (5 ngày cần 10 địa điểm + 10 quán nên khi hết pool mới dùng lại,
///   và không bao giờ lặp ngay trong cùng một ngày nếu pool có từ 2 mục).
/// - Sở thích được map sang category/tags/từ khóa trong tên + mô tả,
///   mục khớp sở thích luôn đứng trước mục không khớp.
/// - Ngân sách/ngày ảnh hưởng cả lựa chọn (mức thấp ưu tiên quán rẻ,
///   điểm ít phí; mức cao ưu tiên quán đắt, trải nghiệm trả phí) lẫn
///   chi phí ước tính: quán lấy một điểm trong khoảng giá thật
///   `priceMinVnd..priceMaxVnd` (mức thấp gần giá min, mức cao gần giá
///   max), còn địa điểm được phân bổ phần ngân sách ngày còn lại theo
///   trọng số loại hình (vé + di chuyển nội thành + trải nghiệm tại
///   điểm; mức cao hiểu là tour/trải nghiệm riêng, mức thấp là tự đi).
///   Tổng ước tính mỗi ngày vì thế quanh mức ngân sách đã chọn
///   (khoảng 0,86–0,94 lần mức/ngày) và tăng dần theo mức.
/// - [variant] xoay vòng thứ tự lựa chọn trong từng nhóm khớp/không
///   khớp sở thích nên "Đổi gợi ý" cho tổ hợp khác thật, nhưng vẫn
///   deterministic: cùng input + cùng variant luôn ra cùng kết quả.

/// 5 sở thích người dùng chọn được trên form gợi ý lộ trình.
const itineraryInterests = <String>[
  'Ẩm thực',
  'Thiên nhiên',
  'Văn hóa',
  'Sống ảo',
  'Thư giãn',
];

/// Một mức ngân sách/ngày trên form.
class ItineraryBudgetOption {
  const ItineraryBudgetOption({
    required this.label,
    required this.shortLabel,
    required this.perDayVnd,
  });

  final String label;

  /// Nhãn ngắn hiện trên thẻ chọn, vd `500N`, `1,2Tr`, `2,5Tr`.
  final String shortLabel;
  final int perDayVnd;
}

/// 3 mức ngân sách/ngày: Tiết kiệm 500N, Vừa phải 1,2Tr, Thoải mái 2,5Tr.
const itineraryBudgetOptions = <ItineraryBudgetOption>[
  ItineraryBudgetOption(
    label: 'Tiết kiệm',
    shortLabel: '500N',
    perDayVnd: 500000,
  ),
  ItineraryBudgetOption(
    label: 'Vừa phải',
    shortLabel: '1,2Tr',
    perDayVnd: 1200000,
  ),
  ItineraryBudgetOption(
    label: 'Thoải mái',
    shortLabel: '2,5Tr',
    perDayVnd: 2500000,
  ),
];

/// Một mốc trong ngày của lộ trình gợi ý (địa điểm hoặc quán ăn).
class SuggestedStop {
  const SuggestedStop({
    required this.dayIndex,
    required this.slotLabel,
    required this.timeLabel,
    required this.estimatedCostVnd,
    this.place,
    this.food,
  }) : assert(place != null || food != null);

  /// Ngày thứ mấy, 1-based.
  final int dayIndex;

  /// `Sáng` / `Trưa` / `Chiều` / `Tối`.
  final String slotLabel;

  /// `08:00` / `12:00` / `15:00` / `19:00`.
  final String timeLabel;

  /// Chi phí ước tính cho mốc này (VND, một người).
  final int estimatedCostVnd;

  /// Địa điểm của mốc Sáng/Chiều, null với mốc quán ăn.
  final PlaceSummary? place;

  /// Quán ăn của mốc Trưa/Tối, null với mốc địa điểm.
  final FoodItem? food;

  bool get isFood => food != null;

  /// Id trong [MockCatalog] (`p_...` hoặc `f_...`).
  String get itemId => place?.id ?? food!.id;

  String get title => place?.originalName ?? place?.name ?? food!.name;

  String get city => place?.city ?? food!.city;

  String get image => place?.image ?? food!.image;

  double get rating => place?.rating ?? food!.rating;

  /// Dòng phụ hiện trên thẻ: loại hình địa điểm, hoặc tên quán + tag.
  String get subtitle {
    final p = place;
    if (p != null) return '${p.category} · ${p.address}';
    final f = food!;
    final tags = f.tags.isEmpty ? '' : ' · ${f.tags.join(' · ')}';
    return '${f.placeName}$tags';
  }

  /// Route chi tiết sẵn có của app cho mục này.
  String get routePath => isFood ? '/food/$itemId' : '/place/$itemId';

  /// Map sang hoạt động của chuyến đi khi lưu thành chuyến thật.
  /// [TripActivity] không có field placeId nên id catalog được giữ
  /// trong id hoạt động; ghi chú giữ khung giờ + địa chỉ/tên quán.
  TripActivity toTripActivity() {
    final p = place;
    return TripActivity(
      id: 'sug_d${dayIndex}_${timeLabel.replaceAll(':', '')}_$itemId',
      dayIndex: dayIndex,
      time: timeLabel,
      title: title,
      category: isFood ? 'Ăn uống' : p!.category,
      costVnd: estimatedCostVnd,
      distanceKm: (food != null && food!.distanceKm > 0)
          ? food!.distanceKm
          : 1.2,
      note: isFood
          ? '$slotLabel · ${food!.placeName}'
          : '$slotLabel · ${p!.address}',
    );
  }
}

/// Một ngày trong lộ trình gợi ý (đủ 4 mốc).
class SuggestedDay {
  const SuggestedDay({required this.dayIndex, required this.stops});

  final int dayIndex;
  final List<SuggestedStop> stops;

  int get totalCostVnd =>
      stops.fold<int>(0, (sum, s) => sum + s.estimatedCostVnd);
}

/// Kết quả gợi ý trọn vẹn cho một lần bấm "Tạo lộ trình gợi ý".
class ItinerarySuggestion {
  const ItinerarySuggestion({
    required this.city,
    required this.budgetPerDayVnd,
    required this.variant,
    required this.interests,
    required this.days,
  });

  final String city;
  final int budgetPerDayVnd;

  /// Phương án thứ mấy (0 = lần tạo đầu, tăng dần mỗi lần đổi gợi ý).
  final int variant;
  final Set<String> interests;
  final List<SuggestedDay> days;

  int get dayCount => days.length;

  int get totalCostVnd => days.fold<int>(0, (sum, d) => sum + d.totalCostVnd);

  List<SuggestedStop> get allStops => [for (final d in days) ...d.stops];

  /// Toàn bộ mốc chuyển thành hoạt động để lưu thành chuyến đi.
  List<TripActivity> toTripActivities() =>
      allStops.map((s) => s.toTripActivity()).toList();
}

/// Từ khóa nhận diện sở thích trên địa điểm (tên + category + mô tả,
/// đã hạ chữ thường) và trên quán ăn (tên + tên quán + tags).
const _placeInterestKeywords = <String, List<String>>{
  'Ẩm thực': [
    'nhà hàng',
    'đồ uống',
    'mua sắm',
    'chợ',
    'cà phê',
    'cafe',
    'lẩu',
    'tạ hiện',
  ],
  'Thiên nhiên': [
    'thiên nhiên',
    'hồ',
    'sông',
    'đồi',
    'thung lũng',
    'vườn',
    'rừng',
    'biển',
    'núi',
  ],
  'Văn hóa': [
    'tham quan',
    'tâm linh',
    'chùa',
    'lăng',
    'văn miếu',
    'nhà thờ',
    'dinh',
    'đại nội',
    'nhà hát',
    'ga ',
    'cầu',
  ],
  'Sống ảo': [
    'cầu',
    'phố',
    'quảng trường',
    'ga ',
    'đồi',
    'hồ',
    'thung lũng',
    'nhà thờ',
    'chợ',
    'cà phê',
    'cafe',
    'forest',
    'tâm linh',
  ],
  'Thư giãn': [
    'thiên nhiên',
    'tâm linh',
    'đồ uống',
    'hồ',
    'sông',
    'chùa',
    'cà phê',
    'cafe',
    'đồi',
  ],
};

const _foodInterestKeywords = <String, List<String>>{
  'Ẩm thực': ['đặc sản', 'nhà hàng'],
  'Thiên nhiên': <String>[],
  'Văn hóa': ['đặc sản'],
  'Sống ảo': ['cà phê', 'kem', 'chè'],
  'Thư giãn': ['cà phê', 'chè'],
};

/// Phí nền theo loại địa điểm (vé vào cổng/trải nghiệm cơ bản, VND).
/// Dùng làm trọng số phân bổ ngân sách và để mức ngân sách thấp ưu
/// tiên điểm ít phí, mức cao ưu tiên trải nghiệm trả phí.
int _placeBaseFeeVnd(String category) => switch (category) {
  'Tâm linh' => 20000,
  'Thiên nhiên' => 30000,
  'Tham quan' => 80000,
  'Đồ uống' => 70000,
  'Mua sắm' => 150000,
  'Giải trí' => 180000,
  'Nhà hàng' => 250000,
  _ => 60000,
};

bool _matchesAny(String haystack, List<String> keywords) =>
    keywords.any(haystack.contains);

/// Category địa điểm khớp trực tiếp với sở thích (nặng hơn khớp từ
/// khóa trong tên/mô tả: điểm Thiên nhiên thật phải đứng trước điểm
/// chỉ nhắc tới "hồ" trong mô tả).
const _placeInterestCategories = <String, List<String>>{
  'Ẩm thực': ['Nhà hàng', 'Đồ uống', 'Mua sắm'],
  'Thiên nhiên': ['Thiên nhiên'],
  'Văn hóa': ['Tham quan', 'Tâm linh'],
  'Sống ảo': <String>[],
  'Thư giãn': ['Thiên nhiên', 'Tâm linh', 'Đồ uống'],
};

/// Tag quán khớp trực tiếp với sở thích.
const _foodInterestTags = <String, List<String>>{
  'Ẩm thực': ['Đặc sản', 'Nhà hàng'],
  'Thiên nhiên': <String>[],
  'Văn hóa': <String>[],
  'Sống ảo': ['Cà phê'],
  'Thư giãn': ['Cà phê'],
};

/// Điểm khớp sở thích của địa điểm: khớp category = 3, khớp từ khóa
/// trong tên/mô tả = 1, cộng dồn theo từng sở thích đã chọn.
int _placeInterestScore(PlaceSummary place, Set<String> interests) {
  final haystack =
      '${place.name} ${place.originalName ?? ''} ${place.category} '
              '${place.description}'
          .toLowerCase();
  var score = 0;
  for (final interest in interests) {
    if ((_placeInterestCategories[interest] ?? const []).contains(
      place.category,
    )) {
      score += 3;
    } else if (_matchesAny(
      haystack,
      _placeInterestKeywords[interest] ?? const [],
    )) {
      score += 1;
    }
  }
  return score;
}

/// Điểm khớp sở thích của quán: khớp tag = 3, khớp từ khóa = 1.
int _foodInterestScore(FoodItem food, Set<String> interests) {
  final haystack = '${food.name} ${food.placeName} ${food.tags.join(' ')}'
      .toLowerCase();
  var score = 0;
  for (final interest in interests) {
    final tags = _foodInterestTags[interest] ?? const [];
    if (food.tags.any(tags.contains)) {
      score += 3;
    } else if (_matchesAny(
      haystack,
      _foodInterestKeywords[interest] ?? const [],
    )) {
      score += 1;
    }
  }
  return score;
}

/// Xoay vòng [items] theo [offset] (âm cũng được) — nền của việc đổi
/// gợi ý: variant khác nhau thì thứ tự lựa chọn khác nhau.
List<T> _rotated<T>(List<T> items, int offset) {
  if (items.length < 2) return List.of(items);
  final start = offset % items.length;
  return [...items.sublist(start), ...items.sublist(0, start)];
}

/// Sắp xếp pool: nhóm khớp sở thích đứng trước nhóm không khớp, trong
/// nhóm xếp theo điểm (sở thích + đánh giá + hợp ngân sách), rồi xoay
/// vòng từng nhóm theo [variant] để đổi gợi ý ra tổ hợp khác mà vẫn
/// giữ ưu tiên sở thích.
List<T> _orderedPool<T>(
  List<T> items, {
  required int Function(T item) interestMatches,
  required double Function(T item) score,
  required int variant,
}) {
  final sorted = List.of(items)
    ..sort((a, b) {
      final byScore = score(b).compareTo(score(a));
      return byScore;
    });
  final matched = sorted.where((e) => interestMatches(e) > 0).toList();
  final unmatched = sorted.where((e) => interestMatches(e) == 0).toList();
  return [..._rotated(matched, variant), ..._rotated(unmatched, variant)];
}

int _roundTo(int value, int step) => (value / step).round() * step;

/// Điểm giá trong khoảng giá thật của quán theo mức ngân sách: mức
/// thấp lấy gần giá min, mức vừa lấy giữa, mức cao lấy gần giá max.
int _foodCostVnd(FoodItem food, int budgetPerDayVnd) {
  final min = food.priceMinVnd;
  final max = food.priceMaxVnd;
  if (min <= 0 || max <= 0 || max < min) {
    return _roundTo((budgetPerDayVnd * 0.12).round(), 1000);
  }
  final quantile = budgetPerDayVnd <= 600000
      ? 0.2
      : budgetPerDayVnd <= 1600000
      ? 0.55
      : 0.9;
  final cost = _roundTo((min + (max - min) * quantile).round(), 1000);
  return cost.clamp(min, max);
}

/// Sinh lộ trình gợi ý. [days] được kẹp trong 1–5; [city] phải có dữ
/// liệu trong [MockCatalog] (Hà Nội/Huế/Đà Lạt trên form).
ItinerarySuggestion generateItinerarySuggestion({
  required String city,
  required int days,
  required Set<String> interests,
  required int budgetPerDayVnd,
  int variant = 0,
}) {
  final dayCount = days.clamp(1, 5);
  final budget = budgetPerDayVnd > 0 ? budgetPerDayVnd : 1200000;
  final places = MockCatalog.placesByCity(city);
  final foods = MockCatalog.foodsByCity(city);
  if (places.isEmpty || foods.isEmpty) {
    throw ArgumentError('Chưa có dữ liệu gợi ý cho thành phố $city');
  }

  // Điểm hợp ngân sách của địa điểm: phí nền càng gần mức chi trải
  // nghiệm mong đợi của ngân sách (12% ngân sách/ngày) càng tốt.
  final desiredPlaceFee = budget * 0.12;
  final placePool = _orderedPool<PlaceSummary>(
    places,
    interestMatches: (p) => _placeInterestScore(p, interests),
    score: (p) =>
        _placeInterestScore(p, interests) * 100 +
        p.rating * 2 -
        ((_placeBaseFeeVnd(p.category) - desiredPlaceFee).abs() /
                desiredPlaceFee *
                10)
            .clamp(0, 20),
    variant: variant,
  );

  // Quán: giá giữa khoảng càng gần mức chi ăn uống mong đợi
  // (14% ngân sách/ngày) càng tốt — ngân sách cao kéo quán đắt lên.
  final desiredFoodSpend = budget * 0.14;
  double foodScore(FoodItem f) {
    final mid = (f.priceMinVnd + f.priceMaxVnd) / 2;
    final fit = mid <= 0
        ? 0.0
        : -((mid - desiredFoodSpend).abs() / desiredFoodSpend * 10).clamp(
            0,
            20,
          );
    return _foodInterestScore(f, interests) * 100 + f.rating * 2 + fit;
  }

  List<FoodItem> orderedFoods(int poolVariant) => _orderedPool<FoodItem>(
    foods,
    interestMatches: (f) => _foodInterestScore(f, interests),
    score: foodScore,
    variant: poolVariant,
  );

  var foodRemaining = orderedFoods(variant);
  var foodCycle = 0;

  FoodItem pickFood({required bool evening, required String? avoidId}) {
    if (foodRemaining.isEmpty) {
      // Hết pool (lộ trình dài hơn số quán của thành phố): nạp lại
      // pool đã xoay thêm một vòng để không lặp y hệt chu kỳ trước.
      foodCycle++;
      foodRemaining = orderedFoods(variant + foodCycle);
    }
    bool isNight(FoodItem f) => f.tags.contains('Ăn đêm');
    // Tối ưu tiên quán Ăn đêm; trưa nhường quán Ăn đêm cho buổi tối
    // khi còn lựa chọn khác.
    final preferred = foodRemaining
        .where((f) => evening ? isNight(f) : !isNight(f))
        .toList();
    final candidates = preferred.isNotEmpty ? preferred : foodRemaining;
    final pick = candidates.firstWhere(
      (f) => f.id != avoidId,
      orElse: () => candidates.first,
    );
    foodRemaining.remove(pick);
    return pick;
  }

  final suggestedDays = <SuggestedDay>[];
  var placeCursor = 0;
  PlaceSummary pickPlace() {
    final place = placePool[placeCursor % placePool.length];
    placeCursor++;
    return place;
  }

  for (var day = 1; day <= dayCount; day++) {
    final morning = pickPlace();
    final lunch = pickFood(evening: false, avoidId: null);
    final afternoon = pickPlace();
    final dinner = pickFood(evening: true, avoidId: lunch.id);

    final lunchCost = _foodCostVnd(lunch, budget);
    final dinnerCost = _foodCostVnd(dinner, budget);

    // Tổng mục tiêu của ngày quanh ngân sách đã chọn, xê dịch nhẹ
    // theo ngày/variant/thành phố cho tự nhiên (0,86–0,94 lần mức/ngày).
    final citySeed = city.codeUnits.fold<int>(0, (sum, c) => sum + c);
    final dayFactor = 0.86 + ((day * 7 + variant * 3 + citySeed) % 5) * 0.02;
    final dayTarget = (budget * dayFactor).round();
    // Phần còn lại sau ăn uống là vé + di chuyển + trải nghiệm tại 2
    // địa điểm, chia theo trọng số phí nền của loại hình.
    final placeBudget = dayTarget - lunchCost - dinnerCost;
    final morningWeight = 1 + _placeBaseFeeVnd(morning.category) / 200000;
    final afternoonWeight = 1 + _placeBaseFeeVnd(afternoon.category) / 200000;
    final morningCost = placeBudget > 0
        ? _roundTo(
            (placeBudget * morningWeight / (morningWeight + afternoonWeight))
                .round(),
            5000,
          )
        : _placeBaseFeeVnd(morning.category);
    final afternoonCost = placeBudget > 0
        ? placeBudget - morningCost
        : _placeBaseFeeVnd(afternoon.category);

    suggestedDays.add(
      SuggestedDay(
        dayIndex: day,
        stops: [
          SuggestedStop(
            dayIndex: day,
            slotLabel: 'Sáng',
            timeLabel: '08:00',
            estimatedCostVnd: morningCost,
            place: morning,
          ),
          SuggestedStop(
            dayIndex: day,
            slotLabel: 'Trưa',
            timeLabel: '12:00',
            estimatedCostVnd: lunchCost,
            food: lunch,
          ),
          SuggestedStop(
            dayIndex: day,
            slotLabel: 'Chiều',
            timeLabel: '15:00',
            estimatedCostVnd: afternoonCost,
            place: afternoon,
          ),
          SuggestedStop(
            dayIndex: day,
            slotLabel: 'Tối',
            timeLabel: '19:00',
            estimatedCostVnd: dinnerCost,
            food: dinner,
          ),
        ],
      ),
    );
  }

  return ItinerarySuggestion(
    city: city,
    budgetPerDayVnd: budget,
    variant: variant,
    interests: Set.of(interests),
    days: suggestedDays,
  );
}
