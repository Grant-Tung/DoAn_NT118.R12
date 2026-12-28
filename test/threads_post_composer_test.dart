import 'dart:convert';

import 'package:flutter/material.dart';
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
import 'package:travelplanner/features/feed/application/feed_provider.dart';
import 'package:travelplanner/features/feed/presentation/post_card.dart';
import 'package:travelplanner/features/profile/presentation/profile_blogger_widgets.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';

/// Đăng bài khung ảnh 4:3:
/// - Mở composer từ "Viết bài" ở Profile: avatar + tên Công Tùng,
///   hint đúng, nút Đăng disabled khi chữ và ảnh đều trống.
/// - Chọn 3 ảnh mẫu, xóa 1 bằng nút ×, gắn địa điểm + cảm xúc,
///   đăng bài 2 ảnh khung 4:3.
/// - Bài hiện đầu Feed, là ô đầu tiên tab Bài viết ở Profile, lưu
///   vào `tp_v1_posts`; tim/lưu/bình luận có phản hồi và được lưu.
/// - Container mới đọc lại SharedPreferences vẫn thấy bài ở đầu Feed.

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

void main() {
  testWidgets(
    'đăng bài 2 ảnh mẫu 4:3 từ Profile -> đầu Feed + tab Bài viết, '
    'đọc lại SharedPreferences còn bài',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = _container(prefs);

      await tester.pumpWidget(_app(container, const ProfileScreen()));
      await _pumpSteps(tester);
      expect(find.text('Viết bài'), findsOneWidget);

      // Mở composer: nút Đăng disabled khi trống cả chữ lẫn ảnh.
      await tester.tap(find.text('Viết bài'));
      await _pumpSteps(tester, 3);
      expect(find.text('Bài viết mới'), findsOneWidget);
      expect(find.text('Công Tùng'), findsWidgets);
      expect(
        find.text('Chia sẻ khoảnh khắc chuyến đi của bạn...'),
        findsOneWidget,
      );
      final publishButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('composer_publish')),
      );
      expect(
        publishButton.onPressed,
        isNull,
        reason: 'chữ và ảnh đều trống thì nút Đăng phải disabled',
      );

      const caption = 'Hoàng hôn ở Hồ Hoàn Kiếm đẹp quá!';
      await tester.enterText(
        find.byKey(const ValueKey('composer_caption')),
        caption,
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('composer_publish')),
            )
            .onPressed,
        isNotNull,
        reason: 'có chữ thì nút Đăng bật',
      );

      // Chọn 3 ảnh mẫu trong app.
      await tester.tap(find.byKey(const ValueKey('composer_tool_photo')));
      await _pumpSteps(tester, 3);
      await tester.tap(find.byKey(const ValueKey('composer_pick_sample')));
      await _pumpSteps(tester, 3);
      for (final i in [0, 1, 2]) {
        await tester.tap(find.byKey(ValueKey('sample_photo_$i')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('sample_photo_confirm')));
      await _pumpSteps(tester, 3);
      // Ảnh thứ 3 nằm ngoài viewport ngang: vuốt hàng ảnh sang trái.
      await tester.drag(
        find.byKey(const ValueKey('composer_image_0')),
        const Offset(-220, 0),
      );
      await _pumpSteps(tester, 2);
      expect(find.byKey(const ValueKey('composer_image_2')), findsOneWidget);

      // Xóa 1 ảnh bằng nút ×, còn đúng 2 ảnh khung 4:3.
      await tester.ensureVisible(
        find.byKey(const ValueKey('composer_remove_image_2')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('composer_remove_image_2')),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('composer_image_2')), findsNothing);
      final ratios = tester
          .widgetList<AspectRatio>(
            find.descendant(
              of: find.byType(ListView).last,
              matching: find.byType(AspectRatio),
            ),
          )
          .map((w) => w.aspectRatio)
          .toList();
      expect(ratios, containsAll(<double>[4 / 3, 4 / 3]));

      // Gắn địa điểm + cảm xúc từ dữ liệu mẫu.
      await tester.tap(find.byKey(const ValueKey('composer_tool_place')));
      await _pumpSteps(tester, 3);
      await tester.tap(find.byKey(const ValueKey('composer_place_0')));
      await _pumpSteps(tester, 3);
      expect(find.text('Hồ Hoàn Kiếm'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('composer_tool_feeling')));
      await _pumpSteps(tester, 3);
      await tester.tap(find.text('😊 Vui vẻ'));
      await _pumpSteps(tester, 3);
      expect(find.text('😊 Vui vẻ'), findsOneWidget);

      // Đăng bài.
      await tester.tap(find.byKey(const ValueKey('composer_publish')));
      await _pumpSteps(tester, 4);
      expect(find.text('Bài viết mới'), findsNothing);
      expect(find.text('Đã đăng bài'), findsOneWidget);

      // Đã lưu vào tp_v1_posts: 1 bài, 2 ảnh asset, đúng caption.
      final raw = prefs.getString(LocalDemoStore.postsKey);
      expect(raw, isNotNull);
      final stored = jsonDecode(raw!) as List<dynamic>;
      expect(stored, hasLength(1));
      final storedPost = stored.single as Map<String, dynamic>;
      expect(storedPost['id'], startsWith('usr_'));
      expect(storedPost['caption'], caption);
      expect(storedPost['authorName'], 'Công Tùng');
      expect(storedPost['authorHandle'], '@congtung.di');
      expect(storedPost['placeName'], 'Hồ Hoàn Kiếm');
      expect(storedPost['feeling'], '😊 Vui vẻ');
      final storedImages = storedPost['images'] as List<dynamic>;
      expect(storedImages, hasLength(2));
      for (final image in storedImages) {
        expect(image, startsWith('assets/images/'));
      }

      // Bài ở đầu Feed và là ô đầu tiên của tab Bài viết ở Profile.
      final feedPosts = container.read(feedProvider).posts;
      expect(feedPosts.first.id, storedPost['id']);
      expect(feedPosts.first.caption, caption);
      expect(feedPosts.first.images, hasLength(2));

      final grid = tester.widget<ProfilePhotoGrid>(
        find.byType(ProfilePhotoGrid),
      );
      expect(grid.tiles.first.postId, storedPost['id']);
      expect(grid.tiles.first.images, hasLength(2));
      // Lưới bài viết ở Profile cũng dùng khung 4:3 như feed/composer.
      final gridView = tester.widget<GridView>(
        find.descendant(
          of: find.byType(ProfilePhotoGrid),
          matching: find.byType(GridView),
        ),
      );
      final gridDelegate =
          gridView.gridDelegate
              as SliverGridDelegateWithFixedCrossAxisCount;
      expect(gridDelegate.childAspectRatio, 4 / 3);

      // Thẻ bài trên Feed: khung 4:3 vuốt ngang, tim/lưu/bình luận
      // đều có phản hồi và ghi lại vào tp_v1_posts.
      await tester.pumpWidget(
        _app(
          container,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Consumer(
                builder: (context, ref, _) {
                  final post = ref.watch(feedProvider).posts.first;
                  return PostCard(
                    post: post,
                    onLike: () =>
                        ref.read(feedProvider.notifier).toggleLike(post.id),
                    onBookmark: () =>
                        ref.read(feedProvider.notifier).toggleSave(post.id),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await _pumpSteps(tester, 3);
      expect(find.text(caption), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      final cardRatio = tester.widget<AspectRatio>(
        find.descendant(
          of: find.byType(PostCard),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(cardRatio.aspectRatio, 4 / 3);
      expect(find.text('1/2'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite_border));
      await _pumpSteps(tester, 2);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(container.read(feedProvider).posts.first.likeCount, 1);

      await tester.tap(find.byIcon(Icons.bookmark_border));
      await _pumpSteps(tester, 2);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(container.read(feedProvider).posts.first.isSaved, isTrue);

      await container
          .read(feedProvider.notifier)
          .addComment(storedPost['id'] as String, 'Công Tùng', 'Đẹp thật!');
      await tester.pump();
      expect(
        container.read(feedProvider).posts.first.comments,
        hasLength(1),
      );
      final afterInteract =
          (jsonDecode(prefs.getString(LocalDemoStore.postsKey)!)
                  as List<dynamic>)
              .single
              as Map<String, dynamic>;
      expect(afterInteract['likeCount'], 1);
      expect(afterInteract['isSaved'], isTrue);
      expect(afterInteract['comments'], hasLength(1));

      // Container mới (như tắt mở lại app): đọc lại SharedPreferences,
      // bài vẫn ở đầu Feed với đủ 2 ảnh.
      final reopened = _container(prefs);
      reopened.read(feedProvider);
      await _pumpSteps(tester, 8);
      final reopenedPosts = reopened.read(feedProvider).posts;
      expect(reopenedPosts, isNotEmpty);
      expect(reopenedPosts.first.id, storedPost['id']);
      expect(reopenedPosts.first.caption, caption);
      expect(reopenedPosts.first.images, hasLength(2));
      expect(reopenedPosts.first.likeCount, 1);

      // Xả timer toast còn treo trước khi kết thúc test.
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('composer không tràn ở 320x700', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = _container(prefs);

    await tester.pumpWidget(_app(container, const ProfileScreen()));
    await _pumpSteps(tester);
    await tester.tap(find.text('Viết bài'));
    await _pumpSteps(tester, 3);
    expect(find.text('Bài viết mới'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
