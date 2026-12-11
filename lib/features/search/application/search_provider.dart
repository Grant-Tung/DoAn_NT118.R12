import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../feed/data/moments_repository.dart';
import '../data/search_models.dart';
import '../data/search_repository.dart';

/// Lịch sử tìm kiếm lưu local (Task 10). Key cũ `search_history_v1`
/// vẫn được đọc một lần để không mất lịch sử của bản trước.
const searchHistoryKey = 'tp_v1_search_history';
const _legacyHistoryKey = 'search_history_v1';
const _blockedKey = 'blocked_users_v1';
const _maxHistory = 10;

class SearchState {
  const SearchState({
    this.query = '',
    this.results,
    this.users = const [],
    this.discover = const [],
    this.history = const [],
    this.blocked = const {},
    this.followingIds = const {},
    this.isLoading = false,
    this.error,
    this.filter = 0, // 0 Tất cả · 1 Địa điểm · 2 Bài đăng · 3 Người dùng · 4 Món ăn · 5 Chuyến đi
  });

  final String query;
  final SearchResults? results;
  final List<SearchUser> users;
  final List<SearchUser> discover;
  final List<String> history;

  /// userId -> blockId (lưu local vì server không có endpoint liệt kê
  /// người đã chặn — xem `search_models.dart`).
  final Map<String, String> blocked;
  final Set<String> followingIds;
  final bool isLoading;
  final String? error;
  final int filter;

  SearchState copyWith({
    String? query,
    SearchResults? results,
    List<SearchUser>? users,
    List<SearchUser>? discover,
    List<String>? history,
    Map<String, String>? blocked,
    Set<String>? followingIds,
    bool? isLoading,
    String? error,
    int? filter,
    bool clearResults = false,
  }) => SearchState(
    query: query ?? this.query,
    results: clearResults ? null : (results ?? this.results),
    users: users ?? this.users,
    discover: discover ?? this.discover,
    history: history ?? this.history,
    blocked: blocked ?? this.blocked,
    followingIds: followingIds ?? this.followingIds,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    filter: filter ?? this.filter,
  );
}

class SearchNotifier extends Notifier<SearchState> {
  Timer? _debounce;

  /// Chỉ lần tìm mới nhất được ghi kết quả (gõ nhanh không bị kết quả
  /// của từ khóa cũ ghi đè).
  int _searchSeq = 0;

  @override
  SearchState build() {
    Future.microtask(_loadLocal);
    Future.microtask(loadDiscover);
    return const SearchState();
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    var history = prefs.getStringList(searchHistoryKey) ?? const <String>[];
    if (history.isEmpty) {
      history = prefs.getStringList(_legacyHistoryKey) ?? const <String>[];
      if (history.isNotEmpty) {
        await prefs.setStringList(searchHistoryKey, history);
      }
    }
    final blockedRaw = prefs.getString(_blockedKey);
    final blocked = <String, String>{};
    if (blockedRaw != null && blockedRaw.isNotEmpty) {
      final decoded = jsonDecode(blockedRaw);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          if (e.value is String) blocked[e.key] = e.value as String;
        }
      }
    }
    state = state.copyWith(history: history, blocked: blocked);
  }

  Future<void> _saveBlocked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_blockedKey, jsonEncode(state.blocked));
  }

  Future<void> loadDiscover() async {
    final repo = ref.read(searchRepositoryProvider);
    try {
      final users = await repo.discoverUsers();
      state = state.copyWith(discover: users);
    } catch (_) {
      // Gợi ý theo dõi là phụ — lỗi thì bỏ qua, không báo.
    }
  }

  void setQuery(String query) {
    state = state.copyWith(query: query, error: null);
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      state = state.copyWith(
        clearResults: true,
        users: const [],
        isLoading: false,
      );
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(query));
  }

  Future<void> _search(String query) async {
    final seq = ++_searchSeq;
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(searchRepositoryProvider);
    try {
      final results = await repo.searchAll(query);
      final users = await repo.searchUsers(query);
      if (seq != _searchSeq) return;
      state = state.copyWith(results: results, users: users, isLoading: false);
    } catch (e) {
      if (seq != _searchSeq) return;
      state = state.copyWith(
        isLoading: false,
        // Chỉ ghi câu ngắn thân thiện — không đổ raw exception lên UI
        // (mẫu màn Auth sau test 3).
        error: 'Không tải được kết quả tìm kiếm.',
      );
    }
  }

  /// Ghi một từ khóa vào lịch sử local `tp_v1_search_history`
  /// (mới nhất trước, không trùng, tối đa 10 mục).
  Future<void> recordHistory(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final history = [
      q,
      ...state.history.where((h) => h != q),
    ].take(_maxHistory).toList();
    state = state.copyWith(history: history);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(searchHistoryKey, history);
  }

  Future<void> submitQuery(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    await recordHistory(q);
    await _search(q);
  }

  Future<void> clearHistory() async {
    state = state.copyWith(history: const []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(searchHistoryKey);
    await prefs.remove(_legacyHistoryKey);
  }

  /// Xóa một mục lịch sử tìm kiếm (nút x trên chip).
  Future<void> removeHistoryItem(String item) async {
    final history = state.history.where((h) => h != item).toList();
    state = state.copyWith(history: history);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(searchHistoryKey, history);
  }

  void setFilter(int filter) => state = state.copyWith(filter: filter);

  /// Theo dõi / bỏ theo dõi (dùng chung endpoint `/following/{userId}`).
  Future<String?> toggleFollow(SearchUser user) async {
    final momentsRepo = ref.read(momentsRepositoryProvider);
    final following = state.followingIds.contains(user.id);
    try {
      if (following) {
        await momentsRepo.unfollowUser(user.id);
        state = state.copyWith(
          followingIds: {...state.followingIds}..remove(user.id),
        );
        return 'Đã bỏ theo dõi @${user.username}.';
      } else {
        await momentsRepo.followUser(user.id);
        state = state.copyWith(followingIds: {...state.followingIds, user.id});
        return 'Đã theo dõi @${user.username}.';
      }
    } catch (e) {
      return 'Thao tác thất bại: $e';
    }
  }

  /// Chặn người dùng. Trả về thông báo lỗi (null khi thành công).
  Future<String?> blockUser(SearchUser user) async {
    final repo = ref.read(searchRepositoryProvider);
    try {
      final blockId = await repo.blockUser(user.id);
      final blocked = Map<String, String>.of(state.blocked)
        ..[user.id] = blockId;
      state = state.copyWith(blocked: blocked);
      await _saveBlocked();
      return null;
    } catch (e) {
      return 'Chặn thất bại: $e';
    }
  }

  /// Bỏ chặn người dùng. Trả về thông báo lỗi (null khi thành công).
  Future<String?> unblockUser(SearchUser user) async {
    final blockId = state.blocked[user.id];
    if (blockId == null || blockId.isEmpty) return 'Không tìm thấy lượt chặn.';
    final repo = ref.read(searchRepositoryProvider);
    try {
      await repo.unblockUser(blockId);
      final blocked = Map<String, String>.of(state.blocked)..remove(user.id);
      state = state.copyWith(blocked: blocked);
      await _saveBlocked();
      return null;
    } catch (e) {
      return 'Bỏ chặn thất bại: $e';
    }
  }
}

final searchProvider = NotifierProvider<SearchNotifier, SearchState>(
  SearchNotifier.new,
);
