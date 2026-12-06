import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/feed_models.dart';
import '../data/feed_repository.dart';

class FeedState {
  const FeedState({
    this.posts = const [],
    this.topActive = const [],
    this.feedEvents = const [],
    this.selectedTab = 0, // 0: Dành cho bạn, 1: Bạn bè
    this.selectedCategory = 'Tất cả',
    this.isLoading = false,
    this.isRefreshing = false,
    this.error,
  });

  final List<FeedPost> posts;
  final List<TopActiveUser> topActive;

  /// §7.2: sự kiện trong feed (backend trả các sự kiện sắp tới).
  final List<FeedEvent> feedEvents;
  final int selectedTab;
  final String selectedCategory;
  final bool isLoading;

  /// Đang tải lại trong khi đã có bài hiển thị (kéo refresh / gọi load()
  /// lần nữa): màn hình giữ bài cũ + hiện thanh loading, KHÔNG hiện
  /// skeleton đè lên danh sách.
  final bool isRefreshing;

  /// Lỗi của lần tải bài gần nhất (null = không lỗi). Màn hình hiện widget
  /// lỗi có nút thử lại thay vì màn trống im lặng khi lỗi mà chưa có bài.
  final String? error;

  FeedState copyWith({
    List<FeedPost>? posts,
    List<TopActiveUser>? topActive,
    List<FeedEvent>? feedEvents,
    int? selectedTab,
    String? selectedCategory,
    bool? isLoading,
    bool? isRefreshing,
    String? error,
    bool clearError = false,
  }) => FeedState(
    posts: posts ?? this.posts,
    topActive: topActive ?? this.topActive,
    feedEvents: feedEvents ?? this.feedEvents,
    selectedTab: selectedTab ?? this.selectedTab,
    selectedCategory: selectedCategory ?? this.selectedCategory,
    isLoading: isLoading ?? this.isLoading,
    isRefreshing: isRefreshing ?? this.isRefreshing,
    error: clearError ? null : (error ?? this.error),
  );
}

class FeedNotifier extends Notifier<FeedState> {
  /// Skeleton phải hiện tối thiểu chừng này khi chưa có bài: backend local
  /// trả trong ~30ms (kiểm chứng live 2026-12-06: for-your ~7ms,
  /// top-active ~8ms, users/places ~6ms) nên không có mức sàn thì
  /// `isLoading` tắt trước khi skeleton kịp vẽ 1 frame — user báo
  /// "không còn phần loading" trên tài khoản chính.
  static const minSkeletonTime = Duration(milliseconds: 600);

  /// Số thứ tự lần load — chỉ lần load mới nhất mới được ghi state, tránh
  /// lần load cũ (đang chờ đủ 600ms) ghi đè dữ liệu mới hơn của lần sau.
  int _loadSeq = 0;

  @override
  FeedState build() {
    // D2: feed KHÔNG tải lại khi chuyển tab rồi quay lại.
    //
    // Cơ chế giữ sống 2 lớp: (1) shell dùng `StatefulShellRoute
    // .indexedStack` nên widget FeedScreen không bị dispose khi chuyển
    // tab dưới; (2) provider này là autoDispose + `ref.keepAlive()` nên
    // kể cả khi widget bị dispose hết (vd: điều hướng sâu rồi quay về
    // bằng route mới) thì state + danh sách bài vẫn sống, `build()` chỉ
    // chạy 1 lần duy nhất trong vòng đời app — lần `load()` đầu tiên là
    // lần duy nhất, cho tới khi có tín hiệu tải lại tường minh.
    //
    // Chỉ tải lại khi: pull-to-refresh / nút "Thử lại" (gọi `load()`),
    // sau khi check-in xong (`checkin_screen.dart` gọi `load()`), hoặc
    // đăng bài mới (prepend trực tiếp vào state, không tải lại).
    // Xem test hồi quy `test/d4_performance_test.dart` (D2).
    ref.keepAlive();
    Future.microtask(load);
    return const FeedState(isLoading: true);
  }

  Future<void> load() async {
    final seq = ++_loadSeq;
    final hadPosts = state.posts.isNotEmpty;
    state = state.copyWith(
      isLoading: true,
      // Đã có bài thì đây là refresh: giữ bài cũ, chỉ báo đang tải lại.
      isRefreshing: hadPosts,
      clearError: true,
    );
    final startedAt = DateTime.now();
    try {
      final repo = ref.read(feedRepositoryProvider);
      // Bài viết quyết định màn hình (lỗi bài → màn lỗi); Top tích cực
      // chỉ là phụ — lỗi của nó không được làm mất cả feed.
      //
      // Fallback mock (Chunk 4, 2026-12-06): demo chạy ĐẦY ĐỦ bằng
      // mock, không cần backend. Khi repo là remote (backend đã cấu
      // hình) mà lỗi hoặc trả rỗng thì rơi về MockFeedRepository để
      // feed vẫn có bài lướt; remote-first vẫn giữ khi backend chạy
      // được. Chỉ áp dụng cho RemoteFeedRepository: repo mock hoặc
      // repo giả trong test lỗi thì giữ nguyên hành vi cũ (màn lỗi
      // có nút "Thử lại", xem test/feed_loading_test.dart).
      Future<List<FeedPost>> loadPosts() async {
        try {
          final posts = await repo.getForYouPosts();
          if (posts.isEmpty && repo is RemoteFeedRepository) {
            return await MockFeedRepository().getForYouPosts();
          }
          return posts;
        } catch (_) {
          if (repo is RemoteFeedRepository) {
            return await MockFeedRepository().getForYouPosts();
          }
          rethrow;
        }
      }

      final postsFuture = loadPosts();
      final topFuture = repo
          .getTopActiveUsers()
          .catchError((_) => <TopActiveUser>[]);
      final results = await Future.wait([postsFuture, topFuture]);
      final posts = results[0] as List<FeedPost>;
      if (!hadPosts) {
        final elapsed = DateTime.now().difference(startedAt);
        if (elapsed < minSkeletonTime) {
          await Future.delayed(minSkeletonTime - elapsed);
        }
      }
      // Đã có lần load mới hơn chen vào thì bỏ kết quả cũ này.
      if (seq != _loadSeq) return;
      state = state.copyWith(
        posts: posts,
        topActive: results[1] as List<TopActiveUser>,
        isLoading: false,
        isRefreshing: false,
      );
      // §7.2: tải sự kiện trong feed + ghi nhận lượt hiển thị của các bài
      // vừa tải (fire-and-forget, không chặn UI; lỗi tự bỏ qua).
      unawaited(loadFeedEvents());
      unawaited(
        recordImpressions(posts.map((p) => p.id).toList()),
      );
    } catch (_) {
      if (seq != _loadSeq) return;
      // Trước đây catch nuốt lỗi rồi chỉ tắt isLoading: màn hình rơi vào
      // empty state "Chưa có bài đăng" — màn trống im lặng, không lỗi,
      // không nút thử lại. Nay ghi lỗi để màn hình hiện widget lỗi.
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        error:
            'Không tải được bài viết. Kiểm tra kết nối mạng rồi thử lại.',
      );
    }
  }

  void selectTab(int index) => state = state.copyWith(selectedTab: index);

  void selectCategory(String cat) => state = state.copyWith(selectedCategory: cat);

  /// §7.2: tải sự kiện trong feed (`GET /feed/events`).
  /// Màn Feed hiển thị `state.feedEvents` thành section "Sự kiện sắp tới"
  /// ở đầu danh sách bài (chỉ hiện khi có sự kiện).
  Future<void> loadFeedEvents() async {
    try {
      final events = await ref.read(feedRepositoryProvider).getFeedEvents();
      state = state.copyWith(feedEvents: events);
    } catch (_) {}
  }

  /// §7.2: gửi phản hồi về 1 nội dung feed (ẩn / ẩn tác giả / không
  /// quan tâm). Lỗi thì bỏ qua êm (không chặn trải nghiệm lướt feed).
  Future<void> sendFeedback(String contentId, String action) async {
    try {
      await ref
          .read(feedRepositoryProvider)
          .sendFeedback(contentId: contentId, action: action);
    } catch (_) {}
  }

  /// §7.2: ghi nhận đã xem các bài đang hiển thị. Lỗi thì bỏ qua êm.
  Future<void> recordImpressions(List<String> contentIds) async {
    try {
      await ref.read(feedRepositoryProvider).recordImpressions(contentIds);
    } catch (_) {}
  }

  Future<void> toggleLike(String postId) async {
    final target = state.posts.cast<FeedPost?>().firstWhere(
      (p) => p?.id == postId,
      orElse: () => null,
    );
    if (target == null) return;
    try {
      final res = await ref
          .read(feedRepositoryProvider)
          .toggleLike(postId, target.isLiked, target.likeCount);
      state = state.copyWith(
        posts: state.posts
            .map(
              (p) => p.id == postId
                  ? p.copyWith(isLiked: res.isLiked, likeCount: res.likeCount)
                  : p,
            )
            .toList(),
      );
    } catch (_) {}
  }

  Future<void> toggleSave(String postId) async {
    final target = state.posts.cast<FeedPost?>().firstWhere(
      (p) => p?.id == postId,
      orElse: () => null,
    );
    if (target == null) return;
    try {
      final saved = await ref
          .read(feedRepositoryProvider)
          .toggleSave(postId, target.isSaved);
      state = state.copyWith(
        posts: state.posts
            .map((p) => p.id == postId ? p.copyWith(isSaved: saved) : p)
            .toList(),
      );
    } catch (_) {}
  }

  Future<void> addComment(
    String postId,
    String authorName,
    String content,
  ) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    try {
      final comment = await ref
          .read(feedRepositoryProvider)
          .addComment(postId, authorName, trimmed);
      state = state.copyWith(
        posts: state.posts.map((p) {
          if (p.id != postId) return p;
          return p.copyWith(comments: [...p.comments, comment]);
        }).toList(),
      );
    } catch (_) {}
  }

  void toggleFollowTopUser(String userId) {
    state = state.copyWith(
      topActive: state.topActive
          .map(
            (u) => u.id == userId ? u.copyWith(isFollowing: !u.isFollowing) : u,
          )
          .toList(),
    );
  }

  void hidePost(String postId) {
    state = state.copyWith(
      posts: state.posts.where((p) => p.id != postId).toList(),
    );
    // §7.2: báo server biết user ẩn bài (fire-and-forget, lỗi tự bỏ qua).
    unawaited(sendFeedback(postId, 'hide'));
  }

  Future<void> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async {
    try {
      final newPost = await ref
          .read(feedRepositoryProvider)
          .createPost(
            authorName: authorName,
            placeName: placeName,
            address: address,
            category: category,
            caption: caption,
          );
      state = state.copyWith(posts: [newPost, ...state.posts]);
    } catch (_) {}
  }
}

final feedProvider =
    NotifierProvider.autoDispose<FeedNotifier, FeedState>(
  FeedNotifier.new,
);
