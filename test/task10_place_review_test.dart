import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/explore/application/review_provider.dart';
import 'package:travelplanner/features/explore/data/review_repository.dart';
import 'package:travelplanner/features/explore/presentation/place_detail_screen.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';

/// Task 10 (phần C) — Đánh giá địa điểm hoàn chỉnh:
/// - Chi tiết địa điểm: danh sách mẫu + của mình, điểm trung bình/số
///   lượng cập nhật khi viết mới.
/// - Sheet viết đánh giá: chấm sao 1–5 bắt buộc (chưa chấm thì nút gửi
///   disabled), nhận xét, đính ảnh mẫu; lưu `tp_v1_reviews` gắn placeId,
///   tên/avatar Công Tùng.
/// - Đánh giá hiện ngay trong chi tiết + tab Đánh giá ở Profile, mở lại
///   app (container mới đọc SharedPreferences) vẫn còn, xóa được.
/// - Không tràn ở 320×700 (sheet + chi tiết) và 360×800.

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

const _user = User(
  id: 'u_congtung',
  email: 'congtung@travelplanner.app',
  displayName: 'Công Tùng',
  username: 'congtung.di',
  role: 'user',
);

ProviderContainer _container(SharedPreferences prefs) {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(const AuthState(user: _user)),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Widget _app(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

Future<void> _pumpSteps(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

Future<void> _loadAppFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

String _avgLabel(double avg, int count) =>
    'Điểm trung bình ${avg.toStringAsFixed(1).replaceAll('.', ',')}'
    ' · $count đánh giá';

void main() {
  setUpAll(_loadAppFonts);

  testWidgets('viết đánh giá 5 sao + ảnh mẫu -> hiện ở chi tiết + tab Đánh giá '
      'Profile, điểm trung bình cập nhật, đọc lại prefs còn, xóa được', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = _container(prefs);

    await tester.pumpWidget(
      _app(container, const PlaceDetailScreen(placeId: 'p_hanoi_1')),
    );
    await _pumpSteps(tester);

    final before = container.read(placeReviewsProvider);
    expect(before.reviews, isNotEmpty, reason: 'phải có đánh giá mẫu');
    expect(before.reviews.every((r) => !r.isMine), isTrue);

    final writeButton = find.byKey(const ValueKey('write_review_button'));
    await tester.ensureVisible(writeButton);
    await _pumpSteps(tester, 2);
    expect(
      find.text(_avgLabel(before.averageScore, before.reviewCount)),
      findsOneWidget,
    );

    // Mở sheet: chưa chấm sao thì nút gửi disabled.
    await tester.tap(writeButton);
    await _pumpSteps(tester, 3);
    expect(find.text('Hãy chấm sao trước khi gửi đánh giá'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('review_submit')))
          .onPressed,
      isNull,
    );

    // Chấm 5 sao + nhận xét + 1 ảnh mẫu.
    await tester.tap(find.byKey(const ValueKey('review_star_5')));
    await tester.pump();
    expect(find.text('Tuyệt vời!'), findsOneWidget);
    const reviewText = 'Hồ đẹp nhất lúc sáng sớm, đi dạo rất thư giãn!';
    await tester.enterText(
      find.byKey(const ValueKey('review_text_field')),
      reviewText,
    );
    await tester.tap(find.byKey(const ValueKey('review_pick_sample')));
    await _pumpSteps(tester, 3);
    await tester.tap(find.byKey(const ValueKey('review_sample_photo_0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('review_sample_confirm')));
    await _pumpSteps(tester, 3);
    expect(find.text('Ảnh mẫu (1/3)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('review_submit')));
    await _pumpSteps(tester, 4);

    // Hiện ngay trong chi tiết, điểm trung bình/số lượng cập nhật.
    expect(find.text(reviewText), findsOneWidget);
    expect(find.text('Công Tùng'), findsWidgets);
    expect(find.textContaining('@congtung.di'), findsOneWidget);
    final after = container.read(placeReviewsProvider);
    expect(after.reviewCount, before.reviewCount + 1);
    expect(after.reviews.first.isMine, isTrue);
    expect(after.reviews.first.overallScore, 5);
    final expectedAvg =
        (before.averageScore * before.reviewCount + 5) / after.reviewCount;
    expect(after.averageScore, closeTo(expectedAvg, 0.001));
    await tester.ensureVisible(find.byKey(const ValueKey('review_summary')));
    await _pumpSteps(tester, 2);
    expect(
      find.text(_avgLabel(after.averageScore, after.reviewCount)),
      findsOneWidget,
    );

    // Đã lưu vào tp_v1_reviews với đủ placeId/tên/avatar/ảnh tương đối.
    final raw = prefs.getString(LocalDemoStore.reviewsKey);
    expect(raw, isNotNull);
    final stored = (jsonDecode(raw!) as List).cast<Map<String, dynamic>>();
    expect(stored, hasLength(1));
    expect(stored.single['placeId'], 'p_hanoi_1');
    expect(stored.single['placeName'], 'Hồ Hoàn Kiếm');
    expect(stored.single['authorName'], 'Công Tùng');
    expect(stored.single['authorHandle'], '@congtung.di');
    expect(stored.single['avatarPath'], 'assets/images/profile_cong_tung.png');
    expect(stored.single['stars'], 5);
    expect(stored.single['text'], reviewText);
    expect(stored.single['createdAt'], isNotEmpty);
    final photos = (stored.single['photoUrls'] as List).cast<String>();
    expect(photos, hasLength(1));
    expect(photos.single, startsWith('assets/'));

    // Tab Đánh giá ở Profile hiện đánh giá vừa viết.
    await tester.pumpWidget(_app(container, const ProfileScreen()));
    await _pumpSteps(tester);
    final reviewsTab = find.widgetWithText(ChoiceChip, 'Đánh giá');
    await tester.ensureVisible(reviewsTab);
    await _pumpSteps(tester, 2);
    await tester.tap(reviewsTab);
    await _pumpSteps(tester, 3);
    expect(find.text(reviewText), findsOneWidget);
    expect(find.text('Hồ Hoàn Kiếm'), findsWidgets);

    // Mở lại app: container mới đọc lại SharedPreferences vẫn còn.
    final container2 = _container(prefs);
    await tester.pumpWidget(
      _app(container2, const PlaceDetailScreen(placeId: 'p_hanoi_1')),
    );
    await _pumpSteps(tester);
    expect(find.text(reviewText), findsOneWidget);
    final reopened = container2.read(placeReviewsProvider);
    expect(reopened.reviewCount, after.reviewCount);
    expect(reopened.reviews.first.isMine, isTrue);
    final mine = await container2.read(myReviewsProvider.future);
    expect(mine, hasLength(1));
    expect(mine.single.text, reviewText);

    // Xóa được đánh giá của mình, kho local cũng sạch.
    final deleteButton = find.byKey(const ValueKey('delete_my_review'));
    await tester.ensureVisible(deleteButton);
    await _pumpSteps(tester, 2);
    await tester.tap(deleteButton);
    await _pumpSteps(tester, 3);
    expect(find.text(reviewText), findsNothing);
    expect(
      container2.read(placeReviewsProvider).reviewCount,
      before.reviewCount,
    );
    final afterDelete = prefs.getString(LocalDemoStore.reviewsKey);
    expect(
      afterDelete == null || (jsonDecode(afterDelete) as List).isEmpty,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    // Để timer toast "Đã xóa đánh giá" chạy hết trước khi kết thúc.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('sheet viết đánh giá + chi tiết không tràn ở 320x700', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = _container(prefs);

    await tester.pumpWidget(
      _app(container, const PlaceDetailScreen(placeId: 'p_hanoi_1')),
    );
    await _pumpSteps(tester);
    final writeButton = find.byKey(const ValueKey('write_review_button'));
    await tester.ensureVisible(writeButton);
    await _pumpSteps(tester, 2);
    expect(tester.takeException(), isNull);

    await tester.tap(writeButton);
    await _pumpSteps(tester, 3);
    await tester.tap(find.byKey(const ValueKey('review_star_4')));
    await tester.enterText(
      find.byKey(const ValueKey('review_text_field')),
      'Nhận xét khá dài để kiểm tra sheet không tràn ở màn hình hẹp 320px, '
      'chữ xuống dòng bình thường và nút gửi vẫn bấm được.',
    );
    await _pumpSteps(tester, 2);
    expect(find.text('Tốt'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('review_submit')))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  test(
    'repository local: lọc theo placeId, activity không vào của tôi',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = MockReviewRepository(store: LocalDemoStore(prefs: prefs));

      final seeds = await repo.getPlaceReviews('p_hue_1');
      expect(seeds, hasLength(3));
      expect(seeds.every((r) => r.placeId == 'p_hue_1'), isTrue);

      await repo.createReview(
        placeId: 'p_hue_1',
        placeName: 'Chùa Thiên Mụ',
        scores: const {'overall': 4},
        text: 'Hoàng hôn đẹp',
        photoUrls: const ['user_media/abc.jpg'],
      );
      await repo.createReview(
        placeId: 'mk_tour_1',
        scores: const {'overall': 5},
        text: 'Tour tốt',
        targetType: 'activity',
      );

      // Instance mới (mở lại app) đọc lại từ prefs.
      final repo2 = MockReviewRepository(store: LocalDemoStore(prefs: prefs));
      final reviews = await repo2.getPlaceReviews('p_hue_1');
      expect(reviews, hasLength(4));
      expect(reviews.first.text, 'Hoàng hôn đẹp');
      expect(reviews.first.photoUrls, ['user_media/abc.jpg']);

      final mine = await repo2.getMyReviews();
      expect(mine, hasLength(1));
      expect(mine.single.placeName, 'Chùa Thiên Mụ');

      await repo2.deleteReview(mine.single.id);
      expect(await repo2.getMyReviews(), isEmpty);
      expect(await repo2.getPlaceReviews('p_hue_1'), hasLength(3));
    },
  );
}
