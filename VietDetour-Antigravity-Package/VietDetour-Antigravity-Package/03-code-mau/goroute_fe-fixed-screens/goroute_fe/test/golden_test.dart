import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/core/router/app_router.dart';
import 'package:goroute_fe/core/theme/app_theme.dart';
import 'package:goroute_fe/shared/widgets/segmented_toggle.dart';

/// Golden renders of the FIXED screens, compared by eye against the real
/// phone screenshots (phone_01..26) — not pixel-compared against a
/// reference, so run with --update-goldens and view the PNGs.
void main() {
  // Load the bundled BeVietnamPro fonts so text measures/renders with the
  // real font. Without this, tests fall back to Ahem (very wide) and every
  // header overflows.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('BeVietnamPro');
    for (final file in [
      'BeVietnamPro-Regular.ttf',
      'BeVietnamPro-Medium.ttf',
      'BeVietnamPro-SemiBold.ttf',
      'BeVietnamPro-Bold.ttf',
      'BeVietnamPro-ExtraBold.ttf',
      'BeVietnamPro-Black.ttf',
      'BeVietnamPro-Italic.ttf',
      'BeVietnamPro-BoldItalic.ttf',
    ]) {
      loader.addFont(rootBundle.load('assets/fonts/$file'));
    }
    await loader.load();
    // MaterialIcons is not auto-loaded in widget tests — load it from the
    // Flutter SDK so Icon widgets render instead of empty boxes.
    final iconBytes = File(
      '${Platform.environment['HOME']}/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ).readAsBytesSync();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(iconBytes.buffer)));
    await iconLoader.load();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2374);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          debugShowCheckedModeBanner: false,
          routerConfig: appRouter,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> go(WidgetTester tester, String route) async {
    appRouter.go(route);
    await tester.pumpAndSettle();
    // Extra frames so asset images finish decoding before the shot.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    // Asset images decode on a real thread: pumpAndSettle alone does not
    // wait for the codec, so goldens captured right after navigation show
    // blank photo areas. A real-time wait fixes it (verified: forest.jpg
    // renders only after runAsync + delay).
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 2000));
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  group('fixed screens', () {
    testWidgets('feed home', (tester) async {
      await pumpApp(tester);
      await go(tester, '/home');
      await shot(tester, '01_feed_home');
    });

    testWidgets('feed friends tab', (tester) async {
      await pumpApp(tester);
      await go(tester, '/home');
      await tester.tap(find.text('Bạn bè'));
      await tester.pumpAndSettle();
      await shot(tester, '02_feed_friends');
    });

    testWidgets('post detail', (tester) async {
      await pumpApp(tester);
      await go(tester, '/home/post');
      await shot(tester, '03_post_detail');
    });

    testWidgets('shared trip story', (tester) async {
      await pumpApp(tester);
      await go(tester, '/home/trip');
      await shot(tester, '04_trip_shared_story');
    });

    testWidgets('shared trip compact', (tester) async {
      await pumpApp(tester);
      await go(tester, '/home/trip');
      // The toggle sits below the hero/ticket/stats/chips — slivers are
      // lazy, so drag until it is built, then tap its right segment
      // ("Lịch trình gọn") by coordinates.
      for (var i = 0; i < 5; i++) {
        if (find.byType(SegmentedToggle).evaluate().isNotEmpty) break;
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      final center = tester.getCenter(find.byType(SegmentedToggle));
      await tester.tapAt(center + const Offset(82, 0));
      await tester.pumpAndSettle();
      await shot(tester, '05_trip_shared_compact');
    });

    testWidgets('my trip 4 tabs', (tester) async {
      await pumpApp(tester);
      await go(tester, '/my-trip');
      await shot(tester, '06_my_trip');
    });

    testWidgets('profile', (tester) async {
      await pumpApp(tester);
      await go(tester, '/profile');
      await shot(tester, '07_profile');
    });

    testWidgets('settings', (tester) async {
      await pumpApp(tester);
      await go(tester, '/profile/settings');
      await shot(tester, '08_settings');
    });

    testWidgets('notifications', (tester) async {
      await pumpApp(tester);
      await go(tester, '/notifications');
      await shot(tester, '09_notifications');
    });

    testWidgets('camera', (tester) async {
      await pumpApp(tester);
      await go(tester, '/camera');
      await shot(tester, '10_camera');
    });

    testWidgets('checkin step 1', (tester) async {
      await pumpApp(tester);
      await go(tester, '/checkin');
      await shot(tester, '11_checkin_step1');
    });

    testWidgets('checkin step 2', (tester) async {
      await pumpApp(tester);
      await go(tester, '/checkin');
      await tester.tap(find.text('Tìm quán, địa danh, địa chỉ...'));
      await tester.pumpAndSettle();
      await shot(tester, '12_checkin_step2');
    });

    testWidgets('add expense', (tester) async {
      await pumpApp(tester);
      await go(tester, '/expense');
      await shot(tester, '13_add_expense');
    });

    testWidgets('create step 1', (tester) async {
      await pumpApp(tester);
      await go(tester, '/create-trip');
      await shot(tester, '14_create_step1');
    });

    testWidgets('create step 2', (tester) async {
      await pumpApp(tester);
      await go(tester, '/create-trip');
      await tester.tap(find.text('Hà Nội'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      await shot(tester, '15_create_step2');
    });

    testWidgets('create step 3', (tester) async {
      await pumpApp(tester);
      await go(tester, '/create-trip');
      await tester.tap(find.text('Hà Nội'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      await shot(tester, '16_create_step3');
    });
  });
}
