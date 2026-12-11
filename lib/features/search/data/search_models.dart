/// Model tìm kiếm tổng + tìm người dùng + chặn.
/// Backend: `GET /v1/api/search?q=` (gom places/posts/users/foods),
/// `GET /v1/api/users/search?q=`, `GET /v1/api/users/discover`,
/// `POST /v1/api/users/blocks` {userId}, `DELETE /v1/api/users/blocks/{id}`
/// LƯU Ý: backend KHÔNG có endpoint liệt kê người đã chặn — danh sách
/// blockId để bỏ chặn được lưu local (SharedPreferences, xem provider).
/// Parse chịu được field thiếu/null.
///
/// Demo offline (Task 10): MockSearchRepository tìm trên MockCatalog +
/// chuyến/bài người dùng tạo lưu local; mỗi kết quả mang sẵn route đích,
/// subtitle và imageUrl để màn tìm kiếm chỉ việc hiển thị + điều hướng.
/// Gộp dấu tiếng Việt về chữ không dấu, viết thường: "Đà Lạt" -> "da lat".
/// Dùng cho cả hai phía (từ khóa và dữ liệu) nên gõ có dấu hay không dấu
/// đều khớp như nhau.
String foldVietnamese(String input) {
  const dia = {
    'à': 'a',
    'á': 'a',
    'ả': 'a',
    'ã': 'a',
    'ạ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'ặ': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ậ': 'a',
    'đ': 'd',
    'è': 'e',
    'é': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ẹ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ệ': 'e',
    'ì': 'i',
    'í': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ị': 'i',
    'ò': 'o',
    'ó': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ọ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ộ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ợ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ụ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ự': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'ỵ': 'y',
  };
  final buf = StringBuffer();
  for (final ch in input.toLowerCase().runes) {
    final c = String.fromCharCode(ch);
    buf.write(dia[c] ?? c);
  }
  return buf.toString().trim();
}

/// [foldedQuery] (đã qua [foldVietnamese]) có nằm trong bất kỳ trường nào
/// của [fields] không (so khớp không dấu, không phân biệt hoa thường).
bool matchesFolded(String foldedQuery, Iterable<String?> fields) {
  if (foldedQuery.isEmpty) return false;
  for (final f in fields) {
    if (f != null && f.isNotEmpty && foldVietnamese(f).contains(foldedQuery)) {
      return true;
    }
  }
  return false;
}

class SearchResultItem {
  const SearchResultItem({
    required this.id,
    required this.name,
    this.username,
    this.subtitle = '',
    this.imageUrl,
    this.route,
  });

  final String id;
  final String name;
  final String? username;

  /// Dòng phụ: thành phố · loại · sao, hoặc ngày đi · điểm đến...
  final String subtitle;

  /// Ảnh thu nhỏ (asset local hoặc URL). Null/rỗng = hiện icon nhóm.
  final String? imageUrl;

  /// Route mở khi chạm kết quả, vd `/place/p_dalat_1`, `/trips/<id>`,
  /// `/shared-trip/<id>`, `/home/post/<id>`. Null = màn tự suy từ nhóm.
  final String? route;

  factory SearchResultItem.fromJson(Map<String, dynamic> json) =>
      SearchResultItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? json['title'] as String? ?? '',
        username: json['username'] as String?,
        subtitle: json['subtitle'] as String? ?? '',
        imageUrl: json['imageUrl'] as String? ?? json['image'] as String?,
        route: json['route'] as String?,
      );
}

class SearchResults {
  const SearchResults({
    this.places = const [],
    this.posts = const [],
    this.users = const [],
    this.foods = const [],
    this.trips = const [],
  });

  final List<SearchResultItem> places;
  final List<SearchResultItem> posts;
  final List<SearchResultItem> users;
  final List<SearchResultItem> foods;

  /// Chuyến đi: chuyến người dùng tạo/chỉnh sửa lưu local + chuyến
  /// công khai mẫu (mock); backend cũ không trả nhóm này thì rỗng.
  final List<SearchResultItem> trips;

  static List<SearchResultItem> _parseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(SearchResultItem.fromJson)
        .toList();
  }

  factory SearchResults.fromJson(Map<String, dynamic> json) => SearchResults(
    places: _parseList(json['places']),
    posts: _parseList(json['posts']),
    users: _parseList(json['users']),
    foods: _parseList(json['foods']),
    trips: _parseList(json['trips']),
  );

  bool get isEmpty =>
      places.isEmpty &&
      posts.isEmpty &&
      users.isEmpty &&
      foods.isEmpty &&
      trips.isEmpty;
}

class SearchUser {
  const SearchUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.bio,
    this.slug,
    this.location = '',
  });

  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String? bio;

  /// Slug mở hồ sơ công khai `/users/<slug>` khi khác [username]
  /// (vd username 'nhungoc' -> slug 'nhungocnguyen', 'maya.food' -> 'maya').
  final String? slug;

  /// Thành phố chính của tác giả, để tìm "da lat" ra cả người ở Đà Lạt.
  final String location;

  String get profileSlug =>
      (slug != null && slug!.isNotEmpty) ? slug! : username;

  factory SearchUser.fromJson(Map<String, dynamic> json) => SearchUser(
    id: json['id'] as String? ?? '',
    username: json['username'] as String? ?? '',
    displayName:
        json['displayName'] as String? ?? json['username'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    bio: json['bio'] as String?,
    slug: json['slug'] as String?,
    location: json['location'] as String? ?? '',
  );
}
