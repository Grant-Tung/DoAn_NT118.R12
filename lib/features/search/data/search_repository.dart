import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_images.dart';
import '../../explore/data/mock_catalog.dart';
import '../../trip_detail/data/trip_itinerary_seed.dart';
import 'search_models.dart';

abstract interface class SearchRepository {
  /// Tìm kiếm tổng hợp (địa điểm/bài đăng/người dùng/món ăn/chuyến đi).
  Future<SearchResults> searchAll(String query);

  /// Tìm người dùng theo username/tên hiển thị.
  Future<List<SearchUser>> searchUsers(String query);

  /// Gợi ý người dùng để theo dõi.
  Future<List<SearchUser>> discoverUsers();

  /// Chặn người dùng. Trả về id của lượt chặn (dùng để bỏ chặn).
  Future<String> blockUser(String userId);

  /// Bỏ chặn theo id lượt chặn.
  Future<void> unblockUser(String blockId);
}

List<SearchUser> _parseUsers(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(SearchUser.fromJson)
      .toList();
}

/// Tìm kiếm demo offline (Task 10): chạy thật trên [MockCatalog]
/// (địa điểm + món ăn) cộng chuyến/bài người dùng tạo lưu local
/// (`tp_v1_trips` / `tp_v1_posts`) và chuyến công khai mẫu. Khớp không
/// dấu tiếng Việt: gõ "da lat" ra Đà Lạt, gõ "Đà Lạt" cũng vậy.
class MockSearchRepository implements SearchRepository {
  MockSearchRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  /// Tối đa kết quả mỗi nhóm để danh sách không quá dài khi quay demo.
  static const _maxPerGroup = 12;

  /// 8 tác giả mẫu, khớp hồ sơ công khai `/users/<slug>`
  /// (xem profile_repository.publicProfileForSlug).
  static const _users = [
    SearchUser(
      id: 'u_mock_1',
      username: 'kimdidau',
      displayName: 'Kim Đi Đâu',
      bio: 'Đi đâu cũng được, miễn là đi.',
      avatarUrl: AppImages.woman2,
      location: 'Huế',
    ),
    SearchUser(
      id: 'u_mock_2',
      username: 'matchaa',
      displayName: 'Matchaa',
      bio: 'Săn mây, cắm trại và cà phê ngon trên cao nguyên.',
      avatarUrl: AppImages.man3,
      location: 'Đà Lạt',
    ),
    SearchUser(
      id: 'u_mock_3',
      username: 'nhungoc',
      slug: 'nhungocnguyen',
      displayName: 'Nhu Ngoc Nguyen',
      bio: 'Cắm trại giữa rừng, cà phê trứng buổi sáng.',
      avatarUrl: AppImages.woman3,
      location: 'Đà Lạt',
    ),
    SearchUser(
      id: 'u_mock_4',
      username: 'maya.food',
      slug: 'maya',
      displayName: 'Maya',
      bio: 'Foodtour là chính, check-in là phụ.',
      avatarUrl: AppImages.woman1,
      location: 'Hà Nội',
    ),
    SearchUser(
      id: 'u_mock_5',
      username: 'linsie',
      displayName: 'Linsie',
      bio: 'Thích phố cổ, đèn lồng và những quán nhỏ ít người biết.',
      avatarUrl: AppImages.woman4,
      location: 'Hội An',
    ),
    SearchUser(
      id: 'u_mock_6',
      username: 'alexanartist',
      displayName: 'alexanartist',
      bio: 'Vẽ lại những nơi mình đi qua.',
      avatarUrl: AppImages.man1,
      location: 'Đà Nẵng',
    ),
    SearchUser(
      id: 'u_mock_7',
      username: 'nghia0183',
      displayName: 'Nghia0183',
      bio: 'Chạy xe dọc biển miền Trung, dừng ở đâu ăn ngon ở đó.',
      avatarUrl: AppImages.man2,
      location: 'Quảng Trị',
    ),
    SearchUser(
      id: 'u_mock_8',
      username: 'congtung.di',
      displayName: 'Công Tùng',
      bio: 'Hà Nội làm nhà, cuối tuần lại xách balo đi.',
      avatarUrl: AppImages.profileCongTung,
      location: 'Hà Nội',
    ),
  ];

  bool _userMatches(SearchUser u, String q) => matchesFolded(q, [
    u.displayName,
    u.username,
    u.profileSlug,
    u.bio,
    u.location,
  ]);

  /// Chuyến khớp từ khóa: bản lưu local trước (chuyến tự tạo + bản đã
  /// sửa của chuyến mẫu), rồi chuyến công khai mẫu chưa có bản local.
  /// Chuyến mẫu đã bị xóa (ẩn) thì không hiện.
  Future<List<SearchResultItem>> _searchTrips(String q) async {
    final hidden = await _store.hiddenSeedIds(LocalDemoStore.tripsKey);
    final items = <SearchResultItem>[];
    final seen = <String>{};

    void add({
      required String id,
      required String title,
      required List<String> destinations,
      required String dateLabel,
      required String coverImage,
    }) {
      if (id.isEmpty || title.isEmpty || hidden.contains(id)) return;
      if (!seen.add(id)) return;
      if (!matchesFolded(q, [title, destinations.join(' ')])) return;
      final subtitle = [
        if (dateLabel.isNotEmpty) dateLabel,
        if (destinations.isNotEmpty) destinations.join(', '),
      ].join(' · ');
      items.add(
        SearchResultItem(
          id: id,
          name: title,
          subtitle: subtitle,
          imageUrl: coverImage.isEmpty ? null : coverImage,
          route: publicSeedTripIds.contains(id)
              ? '/shared-trip/$id'
              : '/trips/$id',
        ),
      );
    }

    for (final json in await _store.readList(LocalDemoStore.tripsKey)) {
      add(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        destinations: [
          for (final d in (json['destinations'] as List? ?? const []))
            d.toString(),
        ],
        dateLabel: json['dateRangeLabel'] as String? ?? '',
        coverImage: json['coverImage'] as String? ?? '',
      );
    }
    for (final trip in publicSeedTrips()) {
      add(
        id: trip.id,
        title: trip.title,
        destinations: trip.destinations,
        dateLabel: trip.dateRangeLabel,
        coverImage: trip.coverImage,
      );
    }
    return items.take(_maxPerGroup).toList();
  }

  /// Bài người dùng tự đăng lưu local (`tp_v1_posts`).
  Future<List<SearchResultItem>> _searchLocalPosts(String q) async {
    final items = <SearchResultItem>[];
    for (final json in await _store.readList(LocalDemoStore.postsKey)) {
      final id = json['id'] as String? ?? '';
      final title = json['title'] as String? ?? '';
      if (id.isEmpty || title.isEmpty) continue;
      if (!matchesFolded(q, [
        title,
        json['caption'] as String?,
        json['placeName'] as String?,
        json['authorName'] as String?,
        json['category'] as String?,
      ])) {
        continue;
      }
      final images = json['images'] as List? ?? const [];
      final subtitle = [
        if ((json['authorName'] as String? ?? '').isNotEmpty)
          json['authorName'] as String,
        if ((json['placeName'] as String? ?? '').isNotEmpty)
          json['placeName'] as String,
      ].join(' · ');
      items.add(
        SearchResultItem(
          id: id,
          name: title,
          subtitle: subtitle,
          imageUrl: images.isEmpty ? null : images.first.toString(),
          route: '/home/post/$id',
        ),
      );
      if (items.length >= _maxPerGroup) break;
    }
    return items;
  }

  @override
  Future<SearchResults> searchAll(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = foldVietnamese(query);
    if (q.isEmpty) return const SearchResults();
    final trips = await _searchTrips(q);
    final posts = await _searchLocalPosts(q);
    return SearchResults(
      places: MockCatalog.places
          .where(
            (p) => matchesFolded(q, [
              p.name,
              p.originalName,
              p.city,
              p.category,
              p.address,
            ]),
          )
          .take(_maxPerGroup)
          .map(
            (p) => SearchResultItem(
              id: p.id,
              name: p.name,
              subtitle:
                  '${p.city} · ${p.category} · ★ ${p.rating.toStringAsFixed(1)}',
              imageUrl: p.image,
              route: '/place/${p.id}',
            ),
          )
          .toList(),
      foods: MockCatalog.foods
          .where(
            (f) => matchesFolded(q, [
              f.name,
              f.city,
              f.placeName,
              f.address,
              ...f.tags,
            ]),
          )
          .take(_maxPerGroup)
          .map(
            (f) => SearchResultItem(
              id: f.id,
              name: f.name,
              subtitle:
                  '${f.city} · ${f.placeName} · ★ ${f.rating.toStringAsFixed(1)}',
              imageUrl: f.image,
              route: '/food/${f.id}',
            ),
          )
          .toList(),
      users: _users
          .where((u) => _userMatches(u, q))
          .map(
            (u) => SearchResultItem(
              id: u.id,
              name: u.displayName,
              username: u.username,
              subtitle: u.location.isEmpty
                  ? '@${u.username}'
                  : '@${u.username} · ${u.location}',
              imageUrl: u.avatarUrl,
              route: '/users/${u.profileSlug}',
            ),
          )
          .toList(),
      trips: trips,
      posts: posts,
    );
  }

  @override
  Future<List<SearchUser>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = foldVietnamese(query);
    if (q.isEmpty) return const [];
    return _users.where((u) => _userMatches(u, q)).toList();
  }

  @override
  Future<List<SearchUser>> discoverUsers() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_users);
  }

  @override
  Future<String> blockUser(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return 'blk_mock_$userId';
  }

  @override
  Future<void> unblockUser(String blockId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
}

class RemoteSearchRepository implements SearchRepository {
  RemoteSearchRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<SearchResults> searchAll(String query) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.search,
      queryParameters: {'q': query},
    );
    return SearchResults.fromJson(res.data ?? const {});
  }

  @override
  Future<List<SearchUser>> searchUsers(String query) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.usersSearch,
      queryParameters: {'q': query, 'limit': 20},
    );
    return _parseUsers(res.data);
  }

  @override
  Future<List<SearchUser>> discoverUsers() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.usersDiscover,
    );
    return _parseUsers(res.data);
  }

  @override
  Future<String> blockUser(String userId) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.usersBlocks,
      data: {'userId': userId},
    );
    return (res.data ?? const {})['id'] as String? ?? '';
  }

  @override
  Future<void> unblockUser(String blockId) async {
    await _dioClient.dio.delete<Map<String, dynamic>>(
      '${ApiConfig.usersBlocks}/$blockId',
    );
  }
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  if (EnvConfig.useMock) return MockSearchRepository();
  return RemoteSearchRepository(ref.watch(dioClientProvider));
});
