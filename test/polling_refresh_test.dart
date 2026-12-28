import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/shared/widgets/app_image.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';

class _CountingFeedRepository extends MockFeedRepository {
  int loads = 0;

  @override
  Future<List<FeedPost>> getForYouPosts() async {
    loads++;
    return super.getForYouPosts();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Feed tự tải lại sau 5 giây khi ở đầu danh sách', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _CountingFeedRepository();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const FeedScreen()),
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
      ProviderScope(
        overrides: [feedRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    final before = repo.loads;
    expect(before, greaterThanOrEqualTo(1));

    // Polling 5 giây: bài/review mới của người khác tự hiện.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(repo.loads, greaterThan(before));

    // Rời màn thì timer bị hủy, không tải nền nữa.
    await tester.pumpWidget(const SizedBox());
    final afterDispose = repo.loads;
    await tester.pump(const Duration(seconds: 6));
    expect(repo.loads, afterDispose);
  });

  testWidgets('AppImage giữ tỉ lệ cover và decode đúng cỡ khung', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: AppImage(
                  path: AppImages.hueTemple,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final image = tester.widget<Image>(find.byType(Image).first);
    expect(image.fit, BoxFit.cover);
    expect(image.filterQuality, FilterQuality.high);
    // Decode theo chiều lớn của khung 320x400 (DPR test = 1),
    // không decode nhỏ hơn khung gây kéo dãn mờ.
    final provider = image.image;
    expect(provider, isA<ResizeImage>());
    final resize = provider as ResizeImage;
    expect(resize.height ?? resize.width, greaterThanOrEqualTo(400));
  });
}
