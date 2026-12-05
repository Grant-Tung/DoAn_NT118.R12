/// Model tìm kiếm tổng + tìm người dùng + chặn.
/// Backend: `GET /v1/api/search?q=` (gom places/posts/users/foods),
/// `GET /v1/api/users/search?q=`, `GET /v1/api/users/discover`,
/// `POST /v1/api/users/blocks` {userId}, `DELETE /v1/api/users/blocks/{id}`
/// (`backend/app/routers/system.py`, `routers/auth_users.py`).
/// LƯU Ý: backend KHÔNG có endpoint liệt kê người đã chặn — danh sách
/// blockId để bỏ chặn được lưu local (SharedPreferences, xem provider).
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class SearchResultItem {
  const SearchResultItem({required this.id, required this.name, this.username});

  final String id;
  final String name;
  final String? username;

  factory SearchResultItem.fromJson(Map<String, dynamic> json) =>
      SearchResultItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        username: json['username'] as String?,
      );
}

class SearchResults {
  const SearchResults({
    this.places = const [],
    this.posts = const [],
    this.users = const [],
    this.foods = const [],
  });

  final List<SearchResultItem> places;
  final List<SearchResultItem> posts;
  final List<SearchResultItem> users;
  final List<SearchResultItem> foods;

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
  );

  bool get isEmpty =>
      places.isEmpty && posts.isEmpty && users.isEmpty && foods.isEmpty;
}

class SearchUser {
  const SearchUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.bio,
  });

  final String id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String? bio;

  factory SearchUser.fromJson(Map<String, dynamic> json) => SearchUser(
    id: json['id'] as String? ?? '',
    username: json['username'] as String? ?? '',
    displayName:
        json['displayName'] as String? ?? json['username'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    bio: json['bio'] as String?,
  );
}
