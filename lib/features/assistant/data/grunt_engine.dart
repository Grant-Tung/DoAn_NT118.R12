import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/env_config.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/data/mock_catalog.dart';

/// Bộ phản hồi của trợ lý Grunt.
///
/// Đường chính là bộ trả lời ngữ cảnh local ([GruntLocalEngine]): nhận
/// diện thành phố (Hà Nội / Huế / Đà Lạt), ăn đêm, lịch trình, ngân sách
/// và gợi ý địa điểm/quán thật từ [MockCatalog] kèm id để UI mở
/// `/place/:id` hoặc `/food/:id`.
///
/// API AI thật chỉ là tùy chọn: chỉ gọi khi người dùng cấp đủ
/// `AI_API_KEY` + `AI_BASE_URL` + `AI_MODEL` qua `--dart-define`
/// (xem [EnvConfig]). Thiếu cấu hình, lỗi mạng hoặc quá 8 giây thì tự
/// chuyển sang bộ local, không hiện lỗi cho người dùng. Không có
/// endpoint/model/key nào bị hardcode trong code.

/// Loại thẻ gợi ý kèm theo câu trả lời của Grunt.
enum GruntSuggestionKind { place, food }

/// Một địa điểm/quán được Grunt gợi ý, bấm vào mở màn chi tiết.
class GruntSuggestion {
  const GruntSuggestion({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final GruntSuggestionKind kind;
  final String title;
  final String subtitle;

  /// Route chi tiết tương ứng trong app.
  String get route =>
      kind == GruntSuggestionKind.food ? '/food/$id' : '/place/$id';
}

/// Câu trả lời của Grunt: nội dung chữ + thẻ gợi ý bấm được.
class GruntReply {
  const GruntReply({
    required this.text,
    this.suggestions = const [],
    this.city,
    this.fromRemote = false,
  });

  final String text;
  final List<GruntSuggestion> suggestions;

  /// Thành phố nhận diện được trong câu hỏi (hoặc ngữ cảnh trước đó),
  /// để UI nhớ cho câu hỏi tiếp theo kiểu "còn ăn đêm thì sao?".
  final String? city;

  /// True khi nội dung chữ đến từ API AI thật, false khi từ bộ local.
  final bool fromRemote;
}

/// Chip câu hỏi nhanh hiển thị trên màn chat Grunt.
const gruntQuickQuestions = <String>[
  'Tối nay ăn gì ở Huế?',
  'Lịch trình 3 ngày ở Đà Lạt',
  'Ngân sách 5 triệu đi Hà Nội',
  'Địa điểm đẹp ở Hà Nội',
  'Ăn đêm ở Đà Lạt có gì ngon?',
];

/// Bộ trả lời ngữ cảnh local của Grunt — chạy hoàn toàn offline,
/// dữ liệu lấy từ [MockCatalog] nên id/tên luôn khớp các màn khác.
class GruntLocalEngine {
  const GruntLocalEngine();

  /// Trả lời [question]. [contextCity] là thành phố của lượt hỏi trước,
  /// dùng khi câu hỏi hiện tại không nhắc tên thành phố.
  GruntReply reply(String question, {String? contextCity}) {
    final q = _normalize(question);
    final city = _detectCity(q) ?? contextCity;

    if (_hasAny(q, const [
      'ngan sach',
      'chi phi',
      'bao nhieu tien',
      'tiet kiem',
    ])) {
      return _budgetReply(q, city);
    }
    if (_hasAny(q, const ['lich trinh', 'ke hoach', 'di dau', 'choi gi']) ||
        (_daysIn(q) != null && _hasAny(q, const ['ngay', 'dem']))) {
      return _itineraryReply(q, city);
    }
    if (_isNightFood(q)) return _foodReply(city, nightOnly: true);
    if (_hasAny(q, const [
      'an gi',
      'quan',
      'mon ngon',
      'am thuc',
      'dac san',
      'ca phe',
      'cafe',
      'nha hang',
      'an uong',
      'bua sang',
      'bua trua',
      'bua toi',
    ])) {
      return _foodReply(city, nightOnly: false);
    }
    if (_hasAny(q, const [
      'thoi tiet',
      'mua khong',
      'nong khong',
      'lanh khong',
    ])) {
      return _weatherReply(city);
    }
    if (_hasAny(q, const [
      'dia diem',
      'diem den',
      'canh dep',
      'check in',
      'check-in',
      'noi nao',
      'tham quan',
      'du lich',
      'dep o',
    ])) {
      return _placeReply(city);
    }
    if (_hasAny(q, const ['xin chao', 'chao grunt', 'hello', 'hi grunt'])) {
      return GruntReply(
        text:
            'Chào bạn, mình là Grunt đây! Mình gợi ý được quán ăn đêm, '
            'lịch trình theo ngày và ngân sách cho Hà Nội, Huế, Đà Lạt. '
            'Bạn thử hỏi "Tối nay ăn gì ở Huế?" xem nhé.',
        suggestions: _mixedSuggestions(city),
        city: city,
      );
    }
    return GruntReply(
      text:
          'Mình chưa chắc ý bạn lắm, nhưng mình giúp được mấy việc này: '
          'gợi ý quán ăn (kể cả ăn đêm), xếp lịch trình theo ngày, ước '
          'tính ngân sách và chọn địa điểm đẹp ở Hà Nội, Huế, Đà Lạt. '
          'Bạn nói rõ thành phố giúp mình nhé!',
      suggestions: _mixedSuggestions(city),
      city: city,
    );
  }

  // -------------------------------------------------------------------
  // Từng nhóm ý định
  // -------------------------------------------------------------------

  GruntReply _foodReply(String? city, {required bool nightOnly}) {
    if (city == null) {
      return GruntReply(
        text:
            'Bạn muốn ăn ở thành phố nào — Hà Nội, Huế hay Đà Lạt? '
            'Mình gợi ý sẵn vài quán được đánh giá cao ở cả 3 nơi, '
            'bấm vào thẻ để xem chi tiết nhé.',
        suggestions: [
          for (final c in MockCatalog.cities)
            if (_topFoods(c, nightOnly: nightOnly).isNotEmpty)
              _foodSuggestion(_topFoods(c, nightOnly: nightOnly).first),
        ],
      );
    }
    final foods = _topFoods(city, nightOnly: nightOnly).take(3).toList();
    final lines = [
      for (final f in foods)
        '• ${f.name} (${f.rating.toStringAsFixed(1)}★, ${_priceRange(f)}, '
            'mở ${f.openHours})',
    ];
    return GruntReply(
      text: nightOnly
          ? 'Ăn đêm ở $city thì mình gợi ý:\n${lines.join('\n')}\n'
                'Bấm vào thẻ bên dưới để xem địa chỉ và thực đơn nhé!'
          : 'Ở $city, mấy quán này đang được khen nhiều:\n'
                '${lines.join('\n')}\n'
                'Bấm vào thẻ bên dưới để xem chi tiết nhé!',
      suggestions: [for (final f in foods) _foodSuggestion(f)],
      city: city,
    );
  }

  GruntReply _placeReply(String? city) {
    if (city == null) {
      return GruntReply(
        text:
            'Bạn định đi Hà Nội, Huế hay Đà Lạt? Mỗi nơi mình có sẵn '
            'danh sách điểm đẹp — gợi ý trước 3 điểm nổi bật nhất của '
            '3 thành phố đây.',
        suggestions: [
          for (final c in MockCatalog.cities)
            if (_topPlaces(c).isNotEmpty) _placeSuggestion(_topPlaces(c).first),
        ],
      );
    }
    final places = _topPlaces(city).take(3).toList();
    final lines = [
      for (final p in places)
        '• ${p.originalName ?? p.name} (${p.rating.toStringAsFixed(1)}★, '
            '${p.category.toLowerCase()}, mở ${p.openHours})',
    ];
    return GruntReply(
      text:
          'Địa điểm đẹp ở $city mình xếp theo đánh giá:\n'
          '${lines.join('\n')}\n'
          'Bấm vào thẻ để xem ảnh, giờ mở cửa và thêm vào chuyến đi nhé!',
      suggestions: [for (final p in places) _placeSuggestion(p)],
      city: city,
    );
  }

  GruntReply _itineraryReply(String q, String? city) {
    final targetCity = city ?? 'Huế';
    final days = _daysIn(q) ?? 3;
    final places = _topPlaces(targetCity);
    final foods = _topFoods(targetCity, nightOnly: false);
    final nightFoods = _topFoods(targetCity, nightOnly: true);

    String placeAt(int i) => places.isEmpty
        ? 'dạo quanh trung tâm'
        : _placeName(places[i % places.length]);
    String foodAt(int i) => foods.isEmpty
        ? 'quán đặc sản địa phương'
        : foods[i % foods.length].name;
    String nightAt(int i) =>
        nightFoods.isEmpty ? foodAt(i) : nightFoods[i % nightFoods.length].name;

    final buffer = StringBuffer(
      'Lịch trình $days ngày ở $targetCity mình xếp thử thế này:\n',
    );
    for (var day = 0; day < days; day++) {
      buffer.writeln(
        'Ngày ${day + 1}: sáng ${placeAt(day * 2)}, trưa ăn ${foodAt(day)}, '
        'chiều ${placeAt(day * 2 + 1)}, tối ${nightAt(day)}.',
      );
    }
    buffer.write(
      'Bạn bấm vào thẻ bên dưới để xem chi tiết từng điểm, hoặc mở '
      'mục Tạo lịch trình để mình xếp giờ giấc cụ thể hơn nhé!',
    );

    return GruntReply(
      text: buffer.toString(),
      suggestions: [
        for (final p in places.take(2)) _placeSuggestion(p),
        for (final f in foods.take(2)) _foodSuggestion(f),
      ],
      city: targetCity,
    );
  }

  GruntReply _budgetReply(String q, String? city) {
    final amount = _amountIn(q);
    final targetCity = city ?? 'Huế';
    final cheapFoods = MockCatalog.foodsByCity(targetCity)
      ..sort((a, b) => a.priceMinVnd.compareTo(b.priceMinVnd));

    if (amount == null) {
      return GruntReply(
        text:
            'Bạn dự tính khoảng bao nhiêu cho chuyến $targetCity? '
            'Ví dụ "ngân sách 5 triệu" — mình sẽ chia thử thành lưu trú, '
            'ăn uống, di chuyển, vé tham quan và dự phòng. Trước mắt, '
            'mấy quán này ở $targetCity giá mềm mà ngon:',
        suggestions: [for (final f in cheapFoods.take(3)) _foodSuggestion(f)],
        city: targetCity,
      );
    }

    String part(double ratio) => _formatVnd((amount * ratio).round());
    return GruntReply(
      text:
          'Với ${_formatVnd(amount)} đi $targetCity, mình chia thử:\n'
          '• Lưu trú (35%): ${part(0.35)}\n'
          '• Ăn uống (30%): ${part(0.30)}\n'
          '• Di chuyển (15%): ${part(0.15)}\n'
          '• Vé tham quan & trải nghiệm (10%): ${part(0.10)}\n'
          '• Dự phòng (10%): ${part(0.10)}\n'
          'Muốn tiết kiệm phần ăn uống thì mấy quán dưới đây ở '
          '$targetCity giá rất mềm:',
      suggestions: [for (final f in cheapFoods.take(3)) _foodSuggestion(f)],
      city: targetCity,
    );
  }

  GruntReply _weatherReply(String? city) {
    final targetCity = city ?? 'Huế';
    final tip = switch (targetCity) {
      'Hà Nội' =>
        'Hà Nội thay đổi theo mùa rõ rệt: hè nóng ẩm, đông se lạnh. '
            'Mang theo áo khoác mỏng và ô gấp là yên tâm.',
      'Đà Lạt' =>
        'Đà Lạt mát quanh năm, sáng sớm và tối khá lạnh (khoảng '
            '15–20°C) nên nhớ mang áo ấm.',
      _ =>
        'Huế nắng mưa thất thường, nhất là cuối năm. Bạn nên mang ô '
            'gấp và xếp điểm ngoài trời vào buổi sáng.',
    };
    return GruntReply(
      text:
          'Mình không xem được thời tiết trực tiếp lúc này, nhưng '
          '$tip Nếu trời đẹp, mấy điểm này ở $targetCity rất đáng đi:',
      suggestions: [
        for (final p in _topPlaces(targetCity).take(3)) _placeSuggestion(p),
      ],
      city: targetCity,
    );
  }

  // -------------------------------------------------------------------
  // Dữ liệu & định dạng
  // -------------------------------------------------------------------

  List<FoodItem> _topFoods(String city, {required bool nightOnly}) {
    final foods = MockCatalog.foodsByCity(city);
    final pool = nightOnly
        ? foods.where((f) => f.tags.contains('Ăn đêm')).toList()
        : foods;
    final result = pool.isEmpty ? foods : pool;
    result.sort((a, b) => b.rating.compareTo(a.rating));
    return result;
  }

  List<PlaceSummary> _topPlaces(String city) {
    final places = MockCatalog.placesByCity(city)
      ..sort((a, b) => b.rating.compareTo(a.rating));
    return places;
  }

  List<GruntSuggestion> _mixedSuggestions(String? city) {
    final targetCity = city ?? 'Huế';
    return [
      for (final f in _topFoods(targetCity, nightOnly: true).take(2))
        _foodSuggestion(f),
      for (final p in _topPlaces(targetCity).take(2)) _placeSuggestion(p),
    ];
  }

  String _placeName(PlaceSummary p) => p.originalName ?? p.name;

  GruntSuggestion _foodSuggestion(FoodItem f) => GruntSuggestion(
    id: f.id,
    kind: GruntSuggestionKind.food,
    title: f.name,
    subtitle: '${f.city} · ${f.rating.toStringAsFixed(1)}★ · ${_priceRange(f)}',
  );

  GruntSuggestion _placeSuggestion(PlaceSummary p) => GruntSuggestion(
    id: p.id,
    kind: GruntSuggestionKind.place,
    title: _placeName(p),
    subtitle: '${p.city} · ${p.rating.toStringAsFixed(1)}★ · ${p.category}',
  );

  String _priceRange(FoodItem f) {
    if (f.priceMinVnd <= 0) return 'giá tùy món';
    if (f.priceMaxVnd <= f.priceMinVnd) return _formatVnd(f.priceMinVnd);
    return '${_formatVnd(f.priceMinVnd)}–${_formatVnd(f.priceMaxVnd)}';
  }

  /// 35000 -> `35k`, 1500000 -> `1,5 triệu`, 5000000 -> `5 triệu`.
  String _formatVnd(int vnd) {
    if (vnd >= 1000000) {
      final trieu = vnd / 1000000;
      final text = trieu == trieu.roundToDouble()
          ? trieu.toStringAsFixed(0)
          : trieu.toStringAsFixed(1).replaceAll('.', ',');
      return '$text triệu';
    }
    if (vnd >= 1000) return '${(vnd / 1000).round()}k';
    return '$vndđ';
  }

  // -------------------------------------------------------------------
  // Nhận diện ý định (không phân biệt dấu tiếng Việt)
  // -------------------------------------------------------------------

  bool _hasAny(String q, List<String> keywords) =>
      keywords.any((k) => q.contains(k));

  bool _isNightFood(String q) => _hasAny(q, const [
    'an dem',
    'an khuya',
    'toi nay an',
    'dem nay an',
    'buoi toi an',
    'an gi toi nay',
  ]);

  String? _detectCity(String q) {
    if (q.contains('ha noi') || q.contains('hanoi')) return 'Hà Nội';
    if (q.contains('da lat') || q.contains('dalat')) return 'Đà Lạt';
    if (RegExp(r'\bhue\b').hasMatch(q)) return 'Huế';
    return null;
  }

  /// Số ngày trong câu hỏi: `3 ngày`, `3N2D`, `2 đêm` (đêm + 1 ngày).
  int? _daysIn(String q) {
    final nd = RegExp(r'(\d+)\s*n\s*(\d+)\s*d').firstMatch(q);
    if (nd != null) return int.parse(nd.group(1)!).clamp(1, 7);
    final days = RegExp(r'(\d+)\s*ngay').firstMatch(q);
    if (days != null) return int.parse(days.group(1)!).clamp(1, 7);
    final nights = RegExp(r'(\d+)\s*dem').firstMatch(q);
    if (nights != null) {
      return (int.parse(nights.group(1)!) + 1).clamp(1, 7);
    }
    return null;
  }

  /// Số tiền trong câu hỏi: `5 triệu`, `5tr`, `500k`, `800 nghìn`.
  int? _amountIn(String q) {
    final match = RegExp(r'(\d+(?:[.,]\d+)?)\s*(trieu|tr|nghin|ngan|k)?\b')
        .firstMatch(q);
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (value == null || value <= 0) return null;
    return switch (match.group(2)) {
      'trieu' || 'tr' => (value * 1000000).round(),
      'nghin' || 'ngan' || 'k' => (value * 1000).round(),
      _ => value >= 100000 ? value.round() : null,
    };
  }

  /// Hạ chữ thường và bỏ dấu để khớp từ khóa cả khi người dùng gõ
  /// không dấu ("an dem o hue" vẫn hiểu).
  String _normalize(String input) {
    const from =
        'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợ'
        'ùúủũụưừứửữựỳýỷỹỵđ';
    const to =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuu'
        'yyyyyd';
    final buffer = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer.toString();
  }
}

/// Hàm POST HTTP, tách ra để test thay bằng bản giả.
typedef GruntHttpPost = Future<http.Response> Function(
  Uri url, {
  Map<String, String>? headers,
  Object? body,
});

/// Dịch vụ hỏi Grunt: API AI thật khi đủ cấu hình, còn lại bộ local.
///
/// Khi gọi API thật, POST thẳng tới `AI_BASE_URL` do người dùng cấp
/// (không tự ghép thêm đường dẫn), kèm `model` và khóa trong header
/// `Authorization: Bearer ...`, thân JSON dạng chat completions phổ
/// biến. Mọi lỗi/timeout đều lặng lẽ quay về bộ local.
class GruntAssistantService {
  GruntAssistantService({
    String apiKey = EnvConfig.aiApiKey,
    String baseUrl = EnvConfig.aiBaseUrl,
    String model = EnvConfig.aiModel,
    GruntLocalEngine localEngine = const GruntLocalEngine(),
    GruntHttpPost? httpPost,
    this.timeout = const Duration(seconds: 8),
  }) : _apiKey = apiKey,
       _baseUrl = baseUrl,
       _model = model,
       _localEngine = localEngine,
       _httpPost = httpPost ?? http.post;

  final String _apiKey;
  final String _baseUrl;
  final String _model;
  final GruntLocalEngine _localEngine;
  final GruntHttpPost _httpPost;

  /// Giới hạn chờ API thật trước khi chuyển sang bộ local.
  final Duration timeout;

  bool get _hasRemoteConfig =>
      _apiKey.trim().isNotEmpty &&
      _baseUrl.trim().isNotEmpty &&
      _model.trim().isNotEmpty;

  Future<GruntReply> reply(String question, {String? contextCity}) async {
    final local = _localEngine.reply(question, contextCity: contextCity);
    if (!_hasRemoteConfig) return local;
    try {
      final remoteText = await _askRemote(question, local).timeout(timeout);
      if (remoteText == null || remoteText.trim().isEmpty) return local;
      return GruntReply(
        text: remoteText.trim(),
        // Thẻ gợi ý vẫn lấy từ catalog local để id luôn mở được.
        suggestions: local.suggestions,
        city: local.city,
        fromRemote: true,
      );
    } catch (_) {
      // Lỗi mạng/timeout/JSON lạ: dùng bộ local, không hiện lỗi.
      return local;
    }
  }

  Future<String?> _askRemote(String question, GruntReply local) async {
    final uri = Uri.tryParse(_baseUrl.trim());
    if (uri == null || !uri.hasScheme) return null;
    final response = await _httpPost(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_apiKey.trim()}',
      },
      body: jsonEncode({
        'model': _model.trim(),
        'messages': [
          {
            'role': 'system',
            'content':
                'Bạn là Grunt, trợ lý du lịch của TravelPlanner. '
                'Trả lời ngắn gọn bằng tiếng Việt, tập trung vào '
                'Hà Nội, Huế, Đà Lạt: quán ăn, lịch trình, ngân sách, '
                'địa điểm. Không bịa giá hay địa chỉ cụ thể.',
          },
          {'role': 'user', 'content': question},
        ],
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    final choices = decoded['choices'];
    if (choices is List && choices.isNotEmpty) {
      final first = choices.first;
      if (first is Map<String, dynamic>) {
        final message = first['message'];
        if (message is Map<String, dynamic> && message['content'] is String) {
          return message['content'] as String;
        }
        if (first['text'] is String) return first['text'] as String;
      }
    }
    for (final key in const ['reply', 'text', 'content']) {
      if (decoded[key] is String) return decoded[key] as String;
    }
    return null;
  }
}

final gruntAssistantServiceProvider = Provider<GruntAssistantService>(
  (ref) => GruntAssistantService(),
);
