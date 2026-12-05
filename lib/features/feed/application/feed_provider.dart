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
  });

  final List<FeedPost> posts;
  final List<TopActiveUser> topActive;

  /// §7.2: sự kiện trong feed (backend hiện trả []).
  final List<FeedEvent> feedEvents;
  final int selectedTab;
  final String selectedCategory;
  final bool isLoading;

  FeedState copyWith({
    List<FeedPost>? posts,
    List<TopActiveUser>? topActive,
    List<FeedEvent>? feedEvents,
    int? selectedTab,
    String? selectedCategory,
    bool? isLoading,
  }) => FeedState(
    posts: posts ?? this.posts,
    topActive: topActive ?? this.topActive,
    feedEvents: feedEvents ?? this.feedEvents,
    selectedTab: selectedTab ?? this.selectedTab,
    selectedCategory: selectedCategory ?? this.selectedCategory,
    isLoading: isLoading ?? this.isLoading,
  );
}

class FeedNotifier extends Notifier<FeedState> {
  @override
  FeedState build() {
    Future.microtask(load);
    return const FeedState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true);
    try {
      final repo = ref.read(feedRepositoryProvider);
      final results = await Future.wait([
        repo.getForYouPosts(),
        repo.getTopActiveUsers(),
      ]);
      state = state.copyWith(
        posts: results[0] as List<FeedPost>,
        topActive: results[1] as List<TopActiveUser>,
        isLoading: false,
      );
      // §7.2: tải sự kiện trong feed + ghi nhận lượt hiển thị của các bài
      // vừa tải (fire-and-forget, không chặn UI; lỗi tự bỏ qua).
      unawaited(loadFeedEvents());
      unawaited(
        recordImpressions(
          (results[0] as List<FeedPost>).map((p) => p.id).toList(),
        ),
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  void selectTab(int index) => state = state.copyWith(selectedTab: index);

  void selectCategory(String cat) => state = state.copyWith(selectedCategory: cat);

  /// §7.2: tải sự kiện trong feed (`GET /feed/events`).
  /// WIRING: màn Feed (`feed_screen.dart`, thuộc agent khác) chưa hiển
  /// thị `state.feedEvents` — gọi `loadFeedEvents()` khi cần dùng.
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

final feedProvider = NotifierProvider<FeedNotifier, FeedState>(
  FeedNotifier.new,
);
