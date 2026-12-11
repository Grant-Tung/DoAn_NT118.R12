import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../explore/data/mock_catalog.dart';
import 'search_models.dart';

abstract interface class SearchRepository {
  /// Tìm kiếm tổng hợp (địa điểm/bài đăng/người dùng/món ăn).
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

class MockSearchRepository implements SearchRepository {
  static const _users = [
    SearchUser(
      id: 'u_mock_1',
      username: 'kimdidau',
      displayName: 'Kim Đi Đâu',
      bio: 'Đi đâu cũng được, miễn là đi.',
    ),
    SearchUser(
      id: 'u_mock_2',
      username: 'matchaa',
      displayName: 'Matchaa',
      bio: 'Săn quán cà phê đẹp.',
    ),
    SearchUser(
      id: 'u_mock_3',
      username: 'nhungoc',
      displayName: 'Nhu Ngoc Nguyen',
      bio: 'Du lịch bụi khắp Việt Nam.',
    ),
  ];

  @override
  Future<SearchResults> searchAll(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.trim().toLowerCase();
    return SearchResults(
      places: MockCatalog.places
          .where(
            (p) =>
                p.name.toLowerCase().contains(q) ||
                (p.originalName?.toLowerCase().contains(q) ?? false) ||
                p.city.toLowerCase().contains(q) ||
                p.category.toLowerCase().contains(q),
          )
          .map((p) => SearchResultItem(id: p.id, name: p.name))
          .toList(),
      foods: MockCatalog.foods
          .where(
            (f) =>
                f.name.toLowerCase().contains(q) ||
                f.city.toLowerCase().contains(q) ||
                f.placeName.toLowerCase().contains(q) ||
                f.tags.any((t) => t.toLowerCase().contains(q)),
          )
          .map((f) => SearchResultItem(id: f.id, name: f.name))
          .toList(),
      users: _users
          .where(
            (u) =>
                u.displayName.toLowerCase().contains(q) ||
                u.username.toLowerCase().contains(q),
          )
          .map(
            (u) => SearchResultItem(
              id: u.id,
              name: u.displayName,
              username: u.username,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<List<SearchUser>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.toLowerCase();
    return _users
        .where(
          (u) =>
              u.displayName.toLowerCase().contains(q) ||
              u.username.toLowerCase().contains(q),
        )
        .toList();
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
