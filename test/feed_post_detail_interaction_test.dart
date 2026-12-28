import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/feed/application/feed_provider.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/post_detail_screen.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';

/// Hồi quy 2 lỗi ở Chi tiết bài viết:
/// 1. Thả tim/lưu trên Feed bị reset khi mở chi tiết (tim 4 đỏ thành
///    3 rỗng, lưu mất): polling 5 giây của FeedScreen gọi
///    `load(silent: true)` ngay cả khi chi tiết đang mở, và repository
///    trả bài gốc chưa tim/chưa lưu ghi đè state. Feed và chi tiết
///    phải dùng chung một nguồn sự thật (`feedProvider`) và tương tác
///    của mình phải sống qua mỗi lần tải lại.
/// 2. Thanh nav nổi của shell (pill cao 64, cách đáy 16) che ô nhập
///    bình luận + nút gửi: ô nhập phải nằm trên pill, kể cả khi bàn
///    phím mở.

const _post = FeedPost(
  id: 'post_1',
  authorName: 'Nhu Ngoc Nguyen',
  authorHandle: '@nhungoc',
  title: 'Airdream Forest Station',
  placeName: 'Airdream Forest Station',
  address: 'Đà Lạt',
  category: 'Đồ uống',
  createdAtLabel: 'Vừa xong',
  caption: 'Quán đẹp',
  rating: 4.4,
  reviewCount: 130,
  foodScore: 5,
  priceScore: 5,
  spaceScore: 5,
  serviceScore: 0,
  likeCount: 3,
  comments: [],
  accentColor: Color(0xFF8B5CF6),
  images: [AppImages.camping],
);

/// Repo giả giống mock thật: mỗi lần tải luôn trả bài gốc 3 tim,
/// chưa tim, chưa lưu, chưa bình luận.
class _FakeFeedRepository implements FeedRepository {
  @override
  Future<List<FeedPost>> getForYouPosts() async => const [_post];

  @override
  Future<List<TopActiveUser>> getTopActiveUsers() async => const [];

  @override
  Future<FeedPost> createPost({
    required String authorName,
    required String placeName,
    required String address,
    required String category,
    required String caption,
  }) async => _post;

  @override
  Future<({bool isLiked, int likeCount})> toggleLike(
    String postId,
    bool currentLiked,
    int currentCount,
  ) async {
    final next = !currentLiked;
    return (
      isLiked: next,
      likeCount: next ? currentCount + 1 : currentCount - 1,
    );
  }

  @override
  Future<bool> toggleSave(String postId, bool currentSaved) async =>
      !currentSaved;

  @override
  Future<FeedComment> addComment(
    String postId,
    String authorName,
    String content,
  ) async => FeedComment(
    id: 'c_test_1',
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

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets(
    'tim/lưu/bình luận giữ nguyên qua polling khi đang ở chi tiết, '
    'ô bình luận nằm trên thanh nav kể cả khi bàn phím mở',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          feedRepositoryProvider.overrideWithValue(_FakeFeedRepository()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const PostDetailScreen(postId: 'post_1'),
          ),
        ),
      );
      // Skeleton tối thiểu 600ms của lần tải đầu.
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);

      // Thả tim + lưu như trên Feed (cùng feedProvider với chi tiết).
      final notifier = container.read(feedProvider.notifier);
      final likeFuture = notifier.toggleLike('post_1');
      await tester.pump();
      await likeFuture;
      final saveFuture = notifier.toggleSave('post_1');
      await tester.pump();
      await saveFuture;
      await tester.pump();

      expect(find.text('4'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);

      // Polling tải lại trong lúc chi tiết đang mở: repo trả bài gốc
      // 3 tim/chưa lưu, nhưng state hiển thị không được reset.
      final pollFuture = notifier.load(silent: true);
      await tester.pump(const Duration(milliseconds: 300));
      await pollFuture;
      await tester.pump();

      final postAfterPoll = container.read(feedProvider).posts.single;
      expect(postAfterPoll.isLiked, isTrue);
      expect(postAfterPoll.likeCount, 4);
      expect(postAfterPoll.isSaved, isTrue);
      expect(find.text('4'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);

      // Ô nhập + nút gửi nằm trên vùng pill nav (đáy pill cách đáy
      // màn 16, cao 64 -> mép trên pill ở 844 - 80).
      const navPillTop = 844 - 80;
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(navPillTop),
      );
      expect(
        tester.getRect(find.byIcon(Icons.send)).bottom,
        lessThanOrEqualTo(navPillTop),
      );

      // Bàn phím mở (viewInsets 300): ô nhập vẫn trên pill nav
      // (pill cũng bị đẩy lên theo bàn phím) và bấm gửi được.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(844 - 300 - 80),
      );
      expect(
        tester.getRect(find.byIcon(Icons.send)).bottom,
        lessThanOrEqualTo(844 - 300 - 80),
      );

      await tester.enterText(find.byType(TextField), 'Hay quá');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hay quá'), findsOneWidget);

      // Bình luận vừa thêm cũng không mất sau lần polling tiếp theo.
      tester.view.viewInsets = const FakeViewPadding();
      final poll2Future = notifier.load(silent: true);
      await tester.pump(const Duration(milliseconds: 300));
      await poll2Future;
      await tester.pump();
      expect(find.text('Hay quá'), findsOneWidget);
      expect(container.read(feedProvider).posts.single.likeCount, 4);
    },
  );
}
