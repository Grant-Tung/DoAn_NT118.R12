import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/feed/application/feed_provider.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/shared/widgets/animated_widgets.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loading của Feed (vòng sửa: skeleton phải hiện rõ khi đang
/// tải (kể cả khi repo trả ngay như cache), lỗi tải phải hiện màn lỗi có
/// nút thử lại thay vì màn trống im lặng, refresh phải hiện indicator
/// trong khi vẫn giữ bài cũ.

const _post1 = FeedPost(
  id: 'post_test_1',
  authorName: 'Tester Một',
  authorHandle: '@tester1',
  title: 'Quán Test Một',
  placeName: 'Quán Test Một',
  address: 'Hà Nội',
  category: 'Nhà hàng',
  createdAtLabel: 'Vừa xong',
  caption: 'Ngon',
  rating: 4.5,
  reviewCount: 10,
  foodScore: 5,
  priceScore: 5,
  spaceScore: 5,
  serviceScore: 5,
  likeCount: 3,
  comments: [],
  accentColor: Color(0xFF10A3FE),
  images: [AppImages.camping],
);

const _post2 = FeedPost(
  id: 'post_test_2',
  authorName: 'Tester Hai',
  authorHandle: '@tester2',
  title: 'Quán Test Hai',
  placeName: 'Quán Test Hai',
  address: 'Đà Lạt',
  category: 'Đồ uống',
  createdAtLabel: 'Vừa xong',
  caption: 'View đẹp',
  rating: 4.0,
  reviewCount: 5,
  foodScore: 4,
  priceScore: 4,
  spaceScore: 5,
  serviceScore: 4,
  likeCount: 1,
  comments: [],
  accentColor: Color(0xFF22A06B),
  images: [AppImages.coffee],
);

const _loadErrorText =
    'Không tải được bài viết. Kiểm tra kết nối mạng rồi thử lại.';

/// Repo giả: điều khiển tay được độ trễ / lỗi của `getForYouPosts`.
class _FakeFeedRepository implements FeedRepository {
  /// Khi đặt, `getForYouPosts` chờ completer này (giả lập repo chậm).
  Completer<List<FeedPost>>? postsCompleter;

  /// Kết quả trả ngay khi không dùng completer.
  List<FeedPost> postsResult = const [_post1];

  /// Khi true, `getForYouPosts` throw (giả lập mất mạng / lỗi server).
  bool throwPosts = false;

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    if (throwPosts) throw Exception('no network');
    if (postsCompleter != null) return postsCompleter!.future;
    return postsResult;
  }

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async => const [];

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async => _post1;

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
  ) async => FeedComment(
    id: 'c_test',
    authorName: authorName,
    content: content,
    createdAtLabel: 'Vừa xong',
  );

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
  Future<List<FeedEvent>> getFeedEvents() async => const [];

  @override
  Future<void> sendFeedback({
    required String contentId,
    required String action,
  }) async {}

  @override
  Future<void> recordImpressions(List<String> contentIds) async {}
}

Future<ProviderContainer> _pumpFeed(
  WidgetTester tester,
  _FakeFeedRepository repo,
) async {
  final container = ProviderContainer(
    overrides: [feedRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const FeedScreen(),
      ),
    ),
  );
  return container;
}

void main() {
  // Feed/Chat nay đọc bài + tin local từ SharedPreferences (Task 9).
  setUp(() => SharedPreferences.setMockInitialValues({}));
  // Nạp font thật (BeVietnamPro) 1 lần cho cả file: font mặc định của
  // test (Ahem) cho độ rộng chữ sai. Nạp trong setUpAll (không nạp trong
  // từng test) để tránh callback system-fonts còn treo lúc dispose cây.
  setUpAll(() async {
    final loader = FontLoader('BeVietnamPro')
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'));
    await loader.load();
  });

  testWidgets('repo chậm → skeleton hiện cho tới khi có bài', (tester) async {
    final repo = _FakeFeedRepository()
      ..postsCompleter = Completer<List<FeedPost>>();
    await _pumpFeed(tester, repo);
    await tester.pump();

    expect(find.byType(SkeletonBox), findsWidgets);
    expect(find.text('Quán Test Một'), findsNothing);

    repo.postsCompleter!.complete([_post1]);
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(SkeletonBox), findsNothing);
    expect(find.text('Quán Test Một'), findsWidgets);
  });

  testWidgets(
    'repo trả ngay (như cache) → skeleton vẫn hiện tối thiểu 600ms',
    (tester) async {
      final repo = _FakeFeedRepository();
      await _pumpFeed(tester, repo);
      await tester.pump();

      // Repo trả ngay nhưng skeleton vẫn phải thấy rõ, không tắt tức thì.
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(find.text('Quán Test Một'), findsNothing);

      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(find.text('Quán Test Một'), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SkeletonBox), findsNothing);
      expect(find.text('Quán Test Một'), findsWidgets);
    },
  );

  testWidgets(
    'repo lỗi → hiện màn lỗi có nút thử lại, không hiện màn trống',
    (tester) async {
      final repo = _FakeFeedRepository()..throwPosts = true;
      await _pumpFeed(tester, repo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(_loadErrorText), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNothing);
      // Không hiện màn trống im lặng "Chưa có bài đăng trong mục này".
      expect(find.text('Chưa có bài đăng trong mục này'), findsNothing);

      // Bấm thử lại khi mạng đã khỏi → hiện bài, hết lỗi.
      repo.throwPosts = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Quán Test Một'), findsWidgets);
      expect(find.text(_loadErrorText), findsNothing);
    },
  );

  testWidgets('refresh khi đã có bài → hiện indicator, giữ bài cũ', (
    tester,
  ) async {
    final repo = _FakeFeedRepository();
    final container = await _pumpFeed(tester, repo);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Quán Test Một'), findsWidgets);

    // Lần load sau chậm: refresh phải báo đang tải rõ ràng.
    repo.postsCompleter = Completer<List<FeedPost>>();
    container.read(feedProvider.notifier).load();
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Quán Test Một'), findsWidgets);
    expect(find.byType(SkeletonBox), findsNothing);

    repo.postsCompleter!.complete([_post2]);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('Quán Test Hai'), findsWidgets);
  });

  testWidgets('refresh lỗi khi đã có bài → banner lỗi + giữ bài cũ', (
    tester,
  ) async {
    final repo = _FakeFeedRepository();
    final container = await _pumpFeed(tester, repo);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Quán Test Một'), findsWidgets);

    repo.throwPosts = true;
    container.read(feedProvider.notifier).load();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Bài cũ vẫn hiện, có banner lỗi + nút thử lại, không màn trống.
    expect(find.text('Quán Test Một'), findsWidgets);
    expect(find.text(_loadErrorText), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('Chưa có bài đăng trong mục này'), findsNothing);
    expect(find.byType(SkeletonBox), findsNothing);
  });

  testWidgets('tab "Dành cho bạn" không bị cắt ở 360×800 và 320×700',
      (tester) async {
    // BAO-CAO-TEST-CUOI §B.3: tab "Dành cho bạn" bị cắt thành
    // "Dành cho..." ở 1080px vì 2 tab chia đều flex 1:1 (chữ dài
    // không đủ chỗ). Sửa: flex 2:1 + cỡ chữ 17.
    const labelStyle = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      fontFamily: 'BeVietnamPro',
    );
    final intrinsic = TextPainter(
      text: const TextSpan(text: 'Dành cho bạn', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    for (final size in [const Size(360, 800), const Size(320, 700)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _FakeFeedRepository();
      await _pumpFeed(tester, repo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('Dành cho bạn'), findsOneWidget);
      expect(find.text('Bạn bè'), findsOneWidget);
      // Chiều rộng cấp cho tab phải >= độ rộng tự nhiên của chữ thì
      // mới không bị ellipsis cắt thành "Dành cho...".
      final allocated =
          tester.getSize(find.text('Dành cho bạn')).width;
      expect(
        allocated,
        greaterThanOrEqualTo(intrinsic.width),
        reason: 'viewport $size',
      );
    }
  });
}
