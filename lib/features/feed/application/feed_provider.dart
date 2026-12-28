import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_images.dart';
import '../../explore/data/review_repository.dart';
import '../data/feed_models.dart';
import '../data/feed_repository.dart';

class FeedState {
  const FeedState({
    this.posts = const [],
    this.reviews = const [],
    this.topActive = const [],
    this.feedEvents = const [],
    this.selectedTab = 0, // giữ tương thích state cũ; Feed chỉ còn một dòng
    this.selectedCategory = 'Tất cả',
    this.isLoading = false,
    this.isRefreshing = false,
    this.error,
  });

  final List<FeedPost> posts;

  /// Đánh giá địa điểm để trộn xen kẽ review/lịch trình chia sẻ ở Feed.
  final List<PlaceReview> reviews;
  final List<TopActiveUser> topActive;

  /// sự kiện trong feed (backend trả các sự kiện sắp tới).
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
    List<PlaceReview>? reviews,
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
    reviews: reviews ?? this.reviews,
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
  /// trả trong ~30ms (kiểm chứng live: for-your ~7ms,
  /// top-active ~8ms, users/places ~6ms) nên không có mức sàn thì
  /// `isLoading` tắt trước khi skeleton kịp vẽ 1 frame — user báo
  /// "không còn phần loading" trên tài khoản chính.
  static const minSkeletonTime = Duration(milliseconds: 600);

  /// Số thứ tự lần load — chỉ lần load mới nhất mới được ghi state, tránh
  /// lần load cũ (đang chờ đủ 600ms) ghi đè dữ liệu mới hơn của lần sau.
  int _loadSeq = 0;

  /// Bài người dùng tự đăng lưu local ở `tp_v1_posts` (mới nhất trước),
  /// gộp lên đầu Feed mỗi lần tải để tắt mở lại app vẫn còn bài.
  final LocalDemoStore _store = LocalDemoStore();

  /// Tương tác của chính người dùng trong phiên này (tim/lưu) theo id
  /// bài — nguồn sự thật duy nhất cho trạng thái tim/lưu, dùng chung
  /// cho Feed và Chi tiết bài viết (cả hai cùng đọc [state.posts]).
  ///
  /// Vì sao cần: repository không trả lại `isLiked`/`isSaved` của mình
  /// khi tải bài (mock trả bài hằng số chưa tim/chưa lưu, remote mapper
  /// không map hai cờ này). Polling 5 giây ở FeedScreen gọi `load()`
  /// ngay cả khi đang mở Chi tiết, nên nếu ghi đè state bằng dữ liệu
  /// vừa tải thì tim 4 đỏ reset thành 3 rỗng, lưu cũng mất. Ghi nhớ
  /// kết quả toggle ở đây và áp lại sau mỗi lần tải để không bị reset.
  /// Đổi tài khoản thì provider bị invalidate (auth) nên map này cũng
  /// được dọn theo, không dính tương tác của tài khoản trước.
  final Map<String, ({bool? isLiked, int? likeCount, bool? isSaved})>
  _interactionOverrides = {};

  /// Bình luận mình vừa thêm trong phiên (bài không phải `usr_`):
  /// lần tải sau repository trả `comments: []` nên phải gộp lại,
  /// cùng lý do với [_interactionOverrides].
  final Map<String, List<FeedComment>> _sessionComments = {};

  void _recordInteraction(
    String postId, {
    bool? isLiked,
    int? likeCount,
    bool? isSaved,
  }) {
    final prev = _interactionOverrides[postId];
    _interactionOverrides[postId] = (
      isLiked: isLiked ?? prev?.isLiked,
      likeCount: likeCount ?? prev?.likeCount,
      isSaved: isSaved ?? prev?.isSaved,
    );
  }

  /// Áp tương tác/bình luận của phiên này lên danh sách vừa tải.
  List<FeedPost> _applySessionInteractions(List<FeedPost> posts) {
    if (_interactionOverrides.isEmpty && _sessionComments.isEmpty) {
      return posts;
    }
    return [
      for (final post in posts)
        () {
          var result = post;
          final override = _interactionOverrides[post.id];
          if (override != null) {
            result = result.copyWith(
              isLiked: override.isLiked,
              likeCount: override.likeCount,
              isSaved: override.isSaved,
            );
          }
          final extra = _sessionComments[post.id];
          if (extra != null && extra.isNotEmpty) {
            final knownIds = {for (final c in result.comments) c.id};
            result = result.copyWith(
              comments: [
                ...result.comments,
                for (final c in extra)
                  if (!knownIds.contains(c.id)) c,
              ],
            );
          }
          return result;
        }(),
    ];
  }

  Future<List<FeedPost>> _loadLocalPosts() async {
    final items = await _store.readList(LocalDemoStore.postsKey);
    return [
      for (final item in items)
        if ((item['id'] as String? ?? '').isNotEmpty) FeedPost.fromJson(item),
    ];
  }

  /// Bài local đứng trước, bài từ repository theo sau (bỏ trùng id).
  List<FeedPost> _withLocalFirst(List<FeedPost> local, List<FeedPost> remote) {
    if (local.isEmpty) return remote;
    final localIds = {for (final p in local) p.id};
    return [
      ...local,
      for (final p in remote)
        if (!localIds.contains(p.id)) p,
    ];
  }

  /// Ghi lại một bài local sau khi tim/lưu/bình luận để lần mở sau
  /// vẫn giữ đúng trạng thái.
  Future<void> _persistLocalPost(FeedPost post) async {
    final items = await _store.readList(LocalDemoStore.postsKey);
    final index = items.indexWhere((e) => e['id'] == post.id);
    if (index < 0) return;
    items[index] = post.toJson();
    await _store.writeList(LocalDemoStore.postsKey, items);
  }

  void _replacePost(FeedPost updated) {
    state = state.copyWith(
      posts: [for (final p in state.posts) p.id == updated.id ? updated : p],
    );
  }

  /// Đánh giá cho Feed chính. Lỗi nguồn đánh giá không được làm mất
  /// bài đăng; bản demo/remote lỗi thì rơi về đánh giá mẫu local.
  Future<List<PlaceReview>> _loadReviews() async {
    final repo = ref.read(reviewRepositoryProvider);
    try {
      return await repo.getReviewFeed(limit: 12);
    } catch (_) {
      if (repo is MockReviewRepository) return const [];
      try {
        return await MockReviewRepository().getReviewFeed(limit: 12);
      } catch (_) {
        return const [];
      }
    }
  }

  @override
  FeedState build() {
    // feed KHÔNG tải lại khi chuyển tab rồi quay lại.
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
    // Xem test hồi quy `test/performance_test.dart`.
    ref.keepAlive();
    Future.microtask(load);
    return const FeedState(isLoading: true);
  }

  /// [silent] = tải nền định kỳ (polling): không bật thanh loading,
  /// không ghi nhận lượt hiển thị, lỗi thì giữ nguyên bài cũ.
  Future<void> load({bool silent = false}) async {
    final seq = ++_loadSeq;
    final hadPosts = state.posts.isNotEmpty;
    if (!silent) {
      state = state.copyWith(
        isLoading: true,
        // Đã có bài thì đây là refresh: giữ bài cũ, chỉ báo đang tải lại.
        isRefreshing: hadPosts,
        clearError: true,
      );
    }
    final startedAt = DateTime.now();
    final localFuture = _loadLocalPosts();
    final reviewsFuture = _loadReviews();
    try {
      final repo = ref.read(feedRepositoryProvider);
      // Bài viết quyết định màn hình (lỗi bài → màn lỗi); Top tích cực
      // chỉ là phụ — lỗi của nó không được làm mất cả feed.
      //
      // Fallback mock: demo chạy ĐẦY ĐỦ bằng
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

      // Bài local đã tải song song từ đầu (localFuture) để không cộng
      // thêm thời gian chờ sau khi bài từ repository đã về.
      final postsFuture = loadPosts();
      final topFuture = repo.getTopActiveUsers().catchError(
        (_) => <TopActiveUser>[],
      );
      final results = await Future.wait([
        postsFuture,
        topFuture,
        reviewsFuture,
      ]);
      final posts = results[0] as List<FeedPost>;
      final reviews = results[2] as List<PlaceReview>;
      if (!hadPosts) {
        final elapsed = DateTime.now().difference(startedAt);
        if (elapsed < minSkeletonTime) {
          await Future.delayed(minSkeletonTime - elapsed);
        }
      }
      // Đã có lần load mới hơn chen vào thì bỏ kết quả cũ này.
      if (seq != _loadSeq) return;
      final merged = _withLocalFirst(await localFuture, posts);
      if (seq != _loadSeq) return;
      state = state.copyWith(
        // Giữ tim/lưu/bình luận của mình qua mỗi lần tải (polling,
        // refresh) — xem _interactionOverrides.
        posts: _applySessionInteractions(merged),
        reviews: reviews,
        topActive: results[1] as List<TopActiveUser>,
        isLoading: false,
        isRefreshing: false,
      );
      // Ghi nhận lượt hiển thị của các bài vừa tải
      // (fire-and-forget, không chặn UI; lỗi tự bỏ qua).
      if (!silent) {
        unawaited(recordImpressions(posts.map((p) => p.id).toList()));
      }
    } catch (_) {
      if (seq != _loadSeq) return;
      // Repository lỗi nhưng bài tự đăng vẫn còn trên máy: hiện chúng
      // thay vì màn lỗi, bài của mình không phụ thuộc mạng.
      final local = await localFuture;
      if (seq != _loadSeq) return;
      if (local.isNotEmpty) {
        final reviews = await reviewsFuture;
        if (seq != _loadSeq) return;
        state = state.copyWith(
          posts: _applySessionInteractions(local),
          reviews: reviews,
          isLoading: false,
          isRefreshing: false,
          clearError: true,
        );
        return;
      }
      // Trước đây catch nuốt lỗi rồi chỉ tắt isLoading: màn hình rơi vào
      // empty state "Chưa có bài đăng" — màn trống im lặng, không lỗi,
      // không nút thử lại. Nay ghi lỗi để màn hình hiện widget lỗi.
      if (silent && state.posts.isNotEmpty) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        error: 'Không tải được bài viết. Kiểm tra kết nối mạng rồi thử lại.',
      );
    }
  }

  void selectTab(int index) => state = state.copyWith(selectedTab: index);

  void selectCategory(String cat) =>
      state = state.copyWith(selectedCategory: cat);

  /// Tải sự kiện (`GET /feed/events`) cho các nơi còn dùng dữ liệu này.
  /// Feed chính không còn hiển thị section sự kiện: danh sách chỉ trộn
  /// bài đăng và đánh giá địa điểm.
  Future<void> loadFeedEvents() async {
    try {
      final events = await ref.read(feedRepositoryProvider).getFeedEvents();
      state = state.copyWith(feedEvents: events);
    } catch (_) {}
  }

  /// gửi phản hồi về 1 nội dung feed (ẩn / ẩn tác giả / không
  /// quan tâm). Lỗi thì bỏ qua êm (không chặn trải nghiệm lướt feed).
  Future<void> sendFeedback(String contentId, String action) async {
    try {
      await ref
          .read(feedRepositoryProvider)
          .sendFeedback(contentId: contentId, action: action);
    } catch (_) {}
  }

  /// ghi nhận đã xem các bài đang hiển thị. Lỗi thì bỏ qua êm.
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
    if (postId.startsWith('usr_')) {
      final liked = !target.isLiked;
      final updated = target.copyWith(
        isLiked: liked,
        likeCount: liked
            ? target.likeCount + 1
            : (target.likeCount - 1).clamp(0, 999999),
      );
      _recordInteraction(
        postId,
        isLiked: updated.isLiked,
        likeCount: updated.likeCount,
      );
      _replacePost(updated);
      await _persistLocalPost(updated);
      return;
    }
    try {
      final res = await ref
          .read(feedRepositoryProvider)
          .toggleLike(postId, target.isLiked, target.likeCount);
      _recordInteraction(
        postId,
        isLiked: res.isLiked,
        likeCount: res.likeCount,
      );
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
    if (postId.startsWith('usr_')) {
      final updated = target.copyWith(isSaved: !target.isSaved);
      _recordInteraction(postId, isSaved: updated.isSaved);
      _replacePost(updated);
      await _persistLocalPost(updated);
      return;
    }
    try {
      final saved = await ref
          .read(feedRepositoryProvider)
          .toggleSave(postId, target.isSaved);
      _recordInteraction(postId, isSaved: saved);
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
    if (postId.startsWith('usr_')) {
      final target = state.posts.cast<FeedPost?>().firstWhere(
        (p) => p?.id == postId,
        orElse: () => null,
      );
      if (target == null) return;
      final updated = target.copyWith(
        comments: [
          ...target.comments,
          FeedComment(
            id: LocalDemoStore.newUserId(),
            authorName: authorName,
            content: trimmed,
            createdAtLabel: 'Vừa xong',
            avatar: AppImages.profileCongTung,
          ),
        ],
      );
      _replacePost(updated);
      await _persistLocalPost(updated);
      return;
    }
    try {
      final comment = await ref
          .read(feedRepositoryProvider)
          .addComment(postId, authorName, trimmed);
      (_sessionComments[postId] ??= []).add(comment);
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
    // báo server biết user ẩn bài (fire-and-forget, lỗi tự bỏ qua).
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

  /// Đăng bài kiểu Threads của tài khoản demo: lưu vào `tp_v1_posts`
  /// (mới nhất đứng đầu) và chèn ngay đầu Feed, tab Bài viết ở Profile
  /// đọc cùng [state.posts] nên cũng thấy bài ngay. [images] là đường
  /// dẫn asset mẫu hoặc đường dẫn tương đối `user_media/...` đã copy
  /// qua [LocalDemoStore.saveLocalMedia] ở màn soạn bài.
  Future<FeedPost> publishLocalPost({
    required String authorName,
    required String authorHandle,
    required String authorAvatar,
    required String caption,
    required List<String> images,
    String placeName = '',
    String address = '',
    String category = 'Chuyến đi',
    String feeling = '',
    String? tripId,
    String attachedTripTitle = '',
    String visibility = 'friends',
  }) async {
    final trimmed = caption.trim();
    final firstLine = trimmed.split('\n').first.trim();
    final post = FeedPost(
      id: LocalDemoStore.newUserId(),
      authorName: authorName,
      authorHandle: authorHandle,
      title: placeName.isNotEmpty
          ? placeName
          : (firstLine.isNotEmpty ? firstLine : 'Khoảnh khắc chuyến đi'),
      placeName: placeName,
      address: address,
      category: category,
      createdAtLabel: 'Vừa xong',
      caption: trimmed,
      rating: 0,
      reviewCount: 0,
      foodScore: 0,
      priceScore: 0,
      spaceScore: 0,
      serviceScore: 0,
      likeCount: 0,
      comments: const [],
      accentColor: const Color(0xFF0284C7),
      images: images,
      authorAvatar: authorAvatar,
      tripId: tripId,
      feeling: feeling,
      attachedTripTitle: attachedTripTitle,
      visibility: visibility,
    );
    final items = await _store.readList(LocalDemoStore.postsKey);
    items.insert(0, post.toJson());
    await _store.writeList(LocalDemoStore.postsKey, items);
    state = state.copyWith(
      posts: [post, ...state.posts.where((p) => p.id != post.id)],
      isLoading: false,
      clearError: true,
    );
    return post;
  }
}

final feedProvider = NotifierProvider.autoDispose<FeedNotifier, FeedState>(
  FeedNotifier.new,
);
