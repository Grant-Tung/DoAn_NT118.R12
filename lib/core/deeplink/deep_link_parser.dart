/// Parse deep link thành route nội bộ của app (P2-11), dạng thuần — test
/// được mà không cần platform channel.
///
/// Hỗ trợ:
/// - Scheme riêng: `ondetour://trip/{id}`, `ondetour://place/{id}`,
///   `ondetour://quest/{id}`, `ondetour://event/{id}`,
///   `ondetour://user/{id}` (cả dạng số nhiều `trips/places/...`).
/// - QR checkpoint do app tự tạo (P1-3):
///   `ondetour://quest/{id}/checkpoint/{cpId}?answer={đáp án}` — giữ
///   nguyên checkpoint + đáp án trong query của `/quests` để màn Quest
///   tự mở đúng quest và nộp đáp án (hướng 3: trước đây chỉ về danh
///   sách quest, đáp án trong QR bị mất).
/// - Vị trí được chia sẻ (P1-11): `ondetour://location?lat=..&lng=..`
///   — trước đây không map (parser trả null, link chết).
/// - App link web theo đặc tả: `https://onestudy.id.vn/goroute/u/{id}`
///   (+ dạng đối xứng `/goroute/trip|place|event/{id}`,
///   `/goroute/quest/{id}/checkpoint/{cpId}`, `/goroute/location?...`).
///
/// Trả về `null` khi link không nhận diện được (route không tồn tại hoặc
/// thiếu id) — caller bỏ qua thay vì crash.
///
/// LƯU Ý: domain `onestudy.id.vn` lấy từ đặc tả (ARCHITECTURE.md §5) nhưng
/// chưa được chứng thực (GET / trả 404) nên App Links verification có thể
/// thất bại; scheme `ondetour://` là đường chắc chắn. Xem MEMORY.md §16.
String? parseDeepLinkToRoute(Uri uri) {
  if (uri.scheme == 'ondetour') {
    // ondetour://trip/{id}: kind nằm ở host, id ở path.
    final parts = <String>[
      if (uri.host.isNotEmpty) uri.host,
      ...uri.pathSegments,
    ];
    if (parts.isEmpty) return null;
    // Vị trí chia sẻ: kind ở host, tọa độ ở query.
    if (parts[0] == 'location') return _locationRoute(uri.queryParameters);
    // QR checkpoint: quest/{id}/checkpoint/{cpId}?answer=...
    if ((parts[0] == 'quest' || parts[0] == 'quests') &&
        parts.length >= 4 &&
        parts[2] == 'checkpoint') {
      return _questCheckpointRoute(parts[1], parts[3], uri.queryParameters);
    }
    return _routeFromKind(parts[0], parts.length > 1 ? parts[1] : '');
  }

  if (uri.scheme == 'https' && uri.host == 'onestudy.id.vn') {
    // https://onestudy.id.vn/goroute/u/{id}: kind + id đều nằm ở path.
    final seg = uri.pathSegments;
    if (seg.length < 2 || seg[0] != 'goroute') return null;
    if (seg[1] == 'location') return _locationRoute(uri.queryParameters);
    if ((seg[1] == 'quest' || seg[1] == 'quests') &&
        seg.length >= 5 &&
        seg[3] == 'checkpoint') {
      return _questCheckpointRoute(seg[2], seg[4], uri.queryParameters);
    }
    if (seg.length < 3) return null;
    final kind = seg[1] == 'u' ? 'user' : seg[1];
    return _routeFromKind(kind, seg[2]);
  }

  return null;
}

/// Route màn Quest kèm tham số deep link của 1 checkpoint: màn danh sách
/// tự mở đúng quest và (khi có đáp án) nộp đáp án đó. Trả về danh sách
/// quest thuần khi thiếu id quest hoặc checkpoint.
String? _questCheckpointRoute(
  String questId,
  String checkpointId,
  Map<String, String> query,
) {
  if (questId.isEmpty || checkpointId.isEmpty) return '/quests';
  final params = <String, String>{
    'quest': questId,
    'checkpoint': checkpointId,
    if (query['answer'] != null && query['answer']!.isNotEmpty)
      'answer': query['answer']!,
  };
  return Uri(path: '/quests', queryParameters: params).toString();
}

/// Route màn Chia sẻ vị trí kèm tọa độ được chia sẻ. Trả về màn vị trí
/// thuần (không tọa độ) khi link không có lat/lng hợp lệ — màn hình tự
/// hiện trạng thái mặc định thay vì chết link.
String _locationRoute(Map<String, String> query) {
  final lat = double.tryParse(query['lat'] ?? '');
  final lng = double.tryParse(query['lng'] ?? '');
  if (lat == null || lng == null) return '/social-location';
  return Uri(
    path: '/social-location',
    queryParameters: {'lat': '$lat', 'lng': '$lng'},
  ).toString();
}

/// Trích route deep link từ một đoạn text được share từ app khác
/// (vd. "Xem chuyến này nè https://onestudy.id.vn/goroute/u/123").
/// Trả về null khi text không chứa link OnDetour nào.
String? extractDeepLinkRoute(String text) {
  final match = _linkPattern.firstMatch(text);
  if (match == null) return null;
  final uri = Uri.tryParse(match.group(0)!);
  if (uri == null) return null;
  return parseDeepLinkToRoute(uri);
}

final _linkPattern = RegExp(
  r'(ondetour://\S+|https://onestudy\.id\.vn/goroute/\S+)',
);

String? _routeFromKind(String kind, String id) {
  if (id.isEmpty) return null;
  return switch (kind) {
    'trip' || 'trips' => '/trips/$id',
    'place' || 'places' => '/place/$id',
    // Chưa có route chi tiết quest theo id — mở danh sách quest.
    'quest' || 'quests' => '/quests',
    'event' || 'events' => '/events/$id',
    'user' || 'users' => '/users/$id',
    _ => null,
  };
}
