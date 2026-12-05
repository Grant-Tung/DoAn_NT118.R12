/// Parse deep link thành route nội bộ của app (P2-11), dạng thuần — test
/// được mà không cần platform channel.
///
/// Hỗ trợ:
/// - Scheme riêng: `ondetour://trip/{id}`, `ondetour://place/{id}`,
///   `ondetour://quest/{id}`, `ondetour://event/{id}`,
///   `ondetour://user/{id}` (cả dạng số nhiều `trips/places/...`).
/// - App link web theo đặc tả: `https://onestudy.id.vn/goroute/u/{id}`
///   (+ dạng đối xứng `/goroute/trip|place|event/{id}`).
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
    return _routeFromKind(parts[0], parts.length > 1 ? parts[1] : '');
  }

  if (uri.scheme == 'https' && uri.host == 'onestudy.id.vn') {
    // https://onestudy.id.vn/goroute/u/{id}: kind + id đều nằm ở path.
    final seg = uri.pathSegments;
    if (seg.length < 3 || seg[0] != 'goroute') return null;
    final kind = seg[1] == 'u' ? 'user' : seg[1];
    return _routeFromKind(kind, seg[2]);
  }

  return null;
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
