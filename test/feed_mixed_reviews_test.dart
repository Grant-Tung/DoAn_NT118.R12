import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/review_repository.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/feed_review_card.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/feed/presentation/post_card.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';

FeedPost _post(
  String id,
  String title, {
  bool isTripShare = false,
  String? tripId,
  bool freeStatus = false,
}) => FeedPost(
  id: id,
  authorName: 'Bạn đồng hành',
  authorHandle: '@bandonghanh',
  title: title,
  placeName: freeStatus ? '' : title,
  address: 'Việt Nam',
  category: isTripShare || freeStatus ? 'Chuyến đi' : 'Tham quan',
  createdAtLabel: 'Vừa xong',
  caption: 'Nội dung $title',
  rating: freeStatus ? 0 : 4.8,
  reviewCount: 12,
  foodScore: freeStatus ? 0 : 5,
  priceScore: freeStatus ? 0 : 4,
  spaceScore: freeStatus ? 0 : 5,
  serviceScore: freeStatus ? 0 : 5,
  likeCount: 3,
  comments: const [],
  accentColor: const Color(0xFF0284C7),
  images: const [AppImages.hueTemple],
  authorAvatar: AppImages.woman2,
  isTripShare: isTripShare,
  tripId: tripId,
  tripDays: isTripShare ? 3 : null,
  tripStops: isTripShare ? 9 : null,
  tripMembers: isTripShare ? 4 : null,
);

const _userReview = PlaceReview(
  id: 'usr_review_feed',
  placeId: 'p_hue_1',
  placeName: 'Chùa Thiên Mụ',
  authorName: 'Công Tùng',
  authorHandle: '@congtung.di',
  avatarPath: AppImages.profileCongTung,
  scores: {'overall': 5},
  text: 'Hoàng hôn ở đây rất đẹp, nên đi vào cuối buổi chiều.',
  createdAt: '2026-12-26T10:00:00',
);

const _seedReview = PlaceReview(
  id: 'seed_review_feed',
  placeId: 'p_hanoi_1',
  placeName: 'Hồ Hoàn Kiếm',
  authorName: 'minhanh.travel',
  avatarPath: AppImages.woman1,
  scores: {'overall': 4},
  text: 'Đi bộ quanh hồ buổi sáng rất dễ chịu.',
  createdAt: '2026-12-25T10:00:00',
);

class _FakeFeedRepository implements FeedRepository {
  @override
  Future<List<FeedPost>> getForYouPosts() async => [
    _post('post_review_1', 'Airdream Forest Station'),
    _post('post_status_free', 'Status tự do không địa điểm', freeStatus: true),
    _post(
      'post_trip_share',
      'Huế 3N2D 2026',
      isTripShare: true,
      tripId: 'trip_hue_2026',
    ),
    _post('post_review_2', 'Quán review hai'),
    _post('post_review_3', 'Quán review ba'),
  ];

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async => const [];

  @override
  Future<List<FeedEvent>> getFeedEvents() async => [
    FeedEvent(
      id: 'evt_test',
      title: 'Sự kiện không được hiện ở Feed chính',
      city: 'Huế',
      startTime: DateTime(2026, 12, 30),
    ),
  ];

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) => throw UnimplementedError();

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) async => (isLiked: !currentLiked, likeCount: currentCount);

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) async =>
      !currentSaved;

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) => throw UnimplementedError();

  @override
  Future<int> createCheckin({
    required String placeName,
    required String caption,
    required int rating,
    required bool isPublic,
    required bool hasPhoto,
    String? placeId,
    bool locationVerified = false,
  }) async => 0;

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) async {}

  @override
  Future<void> recordImpressions(List<String> contentIds) async {}
}

class _FakeReviewRepository implements ReviewRepository {
  @override
  Future<List<PlaceReview>> getReviewFeed({int limit = 20}) async => const [
    _userReview,
    _seedReview,
  ];

  @override
  Future<List<PlaceReview>> getMyReviews() async => const [_userReview];

  @override
  Future<List<PlaceReview>> getPlaceReviews(String placeId) async => const [];

  @override
  Future<PlaceReview> createReview({
    required String placeId,
    String placeName = '',
    required Map<String, int> scores,
    String? text,
    List<String> photoUrls = const [],
    String targetType = 'place',
  }) => throw UnimplementedError();

  @override
  Future<void> deleteReview(String reviewId) async {}

  @override
  Future<({bool eligible, String? reason})> checkEligibility(
    String placeId,
  ) async => (eligible: true, reason: null);

  @override
  Future<String> uploadPhoto(XFile file) async => file.path;
}

Future<void> _pumpFeed(
  WidgetTester tester, {
  Size size = const Size(360, 800),
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      feedRepositoryProvider.overrideWithValue(_FakeFeedRepository()),
      reviewRepositoryProvider.overrideWithValue(_FakeReviewRepository()),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const FeedScreen()),
      GoRoute(
        path: '/place/:id',
        builder: (_, state) =>
            Scaffold(body: Text('place:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/home/post/:id',
        builder: (_, state) =>
            Scaffold(body: Text('post:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/shared-trip/:id',
        builder: (_, state) =>
            Scaffold(body: Text('shared-trip:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/search',
        builder: (_, _) => const Scaffold(body: Text('search')),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const Scaffold(body: Text('notifications')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  setUpAll(() async {
    final loader = FontLoader('BeVietnamPro')
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'));
    await loader.load();
  });

  testWidgets(
    'Feed một dòng: review bạn bè + lịch trình chia sẻ, không tab/sự kiện/status',
    (tester) async {
      await _pumpFeed(tester);

      expect(find.text('Feed'), findsOneWidget);
      expect(find.text('Dành cho bạn'), findsNothing);
      expect(find.text('Bạn bè'), findsNothing);
      expect(find.text('Sự kiện sắp tới'), findsNothing);
      expect(find.text('Xem tất cả'), findsNothing);
      expect(find.text('Chuyến đi'), findsWidgets);
      expect(find.text('Nhà hàng'), findsOneWidget);
      expect(find.text('Đồ uống'), findsOneWidget);
      expect(find.text('Status tự do không địa điểm'), findsNothing);
      expect(find.byType(PostCard), findsWidgets);
      expect(find.byType(FeedReviewCard), findsWidgets);

      final builtTypes = find
          .byWidgetPredicate((w) => w is PostCard || w is FeedReviewCard)
          .evaluate()
          .map((e) => e.widget.runtimeType)
          .toList();
      expect(builtTypes.take(2), [PostCard, FeedReviewCard]);

      final tripButton = find.text('Xem lịch trình');
      await tester.scrollUntilVisible(
        tripButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SharedTripCard), findsOneWidget);
      expect(find.text('Huế 3N2D 2026'), findsWidgets);
    },
  );

  testWidgets('bấm Xem lịch trình mở shared-trip detail', (tester) async {
    await _pumpFeed(tester);
    final tripButton = find.text('Xem lịch trình');
    await tester.scrollUntilVisible(
      tripButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(tripButton);
    await tester.pumpAndSettle();
    expect(find.text('shared-trip:trip_hue_2026'), findsOneWidget);
  });

  testWidgets('bấm thẻ review mở chi tiết địa điểm', (tester) async {
    await _pumpFeed(tester);
    final reviewFinder = find.byKey(
      const ValueKey('feed_review_usr_review_feed'),
    );
    await tester.scrollUntilVisible(
      reviewFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Công Tùng'), findsWidgets);
    expect(find.text('5/5'), findsOneWidget);
    expect(find.text('Chùa Thiên Mụ'), findsOneWidget);

    await tester.tap(reviewFinder);
    await tester.pumpAndSettle();
    expect(find.text('place:p_hue_1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chip Chuyến đi chỉ hiện lịch trình chia sẻ', (tester) async {
    await _pumpFeed(tester);
    await tester.tap(find.text('Chuyến đi').first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(SharedTripCard), findsOneWidget);
    expect(find.byType(FeedReviewCard), findsNothing);
    expect(find.text('Airdream Forest Station'), findsNothing);
  });

  testWidgets('bài usr_ đăng local vẫn đứng đầu Feed', (tester) async {
    final localPost = _post(
      'usr_local_post',
      'Bài mới của tôi',
      freeStatus: true,
    );
    SharedPreferences.setMockInitialValues({
      LocalDemoStore.postsKey: jsonEncode([localPost.toJson()]),
    });

    await _pumpFeed(tester);

    final firstPost = tester.widget<PostCard>(find.byType(PostCard).first);
    expect(firstPost.post.id, 'usr_local_post');
    expect(find.text('Bài mới của tôi'), findsWidgets);
  });

  testWidgets('320x700 dark mode: thẻ đánh giá không tràn', (tester) async {
    await _pumpFeed(
      tester,
      size: const Size(320, 700),
      theme: AppTheme.darkTheme,
    );

    final reviewFinder = find.byKey(
      const ValueKey('feed_review_usr_review_feed'),
    );
    await tester.scrollUntilVisible(
      reviewFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(reviewFinder, findsOneWidget);
    expect(tester.getSize(reviewFinder).width, lessThanOrEqualTo(288));
    expect(tester.takeException(), isNull);
  });
}
