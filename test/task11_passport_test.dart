import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/passport/data/passport_models.dart';
import 'package:travelplanner/features/passport/data/passport_repository.dart';
import 'package:travelplanner/features/passport/presentation/passport_screen.dart';

/// Task 11 hạng mục 1 — Passport: thống kê 3 miền (5+6+3=14 tỉnh),
/// bản đồ ghim tỉnh đã đi, lưới 12 huy hiệu, timeline chuyến đã qua.
/// Render đủ ở 320x700 / 360x800 / 412x915, Light & Dark, 0 tràn.

Future<void> _loadFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-ExtraBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Black.ttf'));
  await loader.load();
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _app(SharedPreferences prefs, {required bool dark}) {
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => const PassportScreen())],
  );
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Cuộn tab Tổng quan xuống cuối để mọi ô lưới được build.
Future<void> _scrollOverviewToEnd(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  for (var i = 0; i < 6; i++) {
    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  group('dữ liệu demo 14 tỉnh / 12 huy hiệu', () {
    test('catalog 14 tỉnh: 5 Bắc + 6 Trung + 3 Nam, có tọa độ', () {
      expect(visitedProvinceCatalog.length, 14);
      final counts = regionCounts(visitedProvinceCatalog);
      expect(counts[VietnamRegion.north], 5);
      expect(counts[VietnamRegion.central], 6);
      expect(counts[VietnamRegion.south], 3);
      expect(counts.values.fold<int>(0, (a, b) => a + b), 14);
      for (final province in visitedProvinceCatalog) {
        expect(province.lat, inInclusiveRange(8, 24), reason: province.name);
        expect(province.lng, inInclusiveRange(102, 110), reason: province.name);
      }
    });

    test('mock repository khớp Profile: 14 tỉnh, 12 tem, timeline', () async {
      final repo = MockPassportRepository();
      final passport = await repo.getMyPassport();
      expect(passport.provinces.length, 14);
      expect(passport.stamps, 12);
      expect(resolveVisitedProvinces(passport.provinces).length, 14);
      final points = await repo.getMapPoints();
      expect(points.length, 14);
      expect(points.every((p) => p.hasCoords), isTrue);
      final timeline = await repo.getTimeline();
      expect(timeline.length, greaterThanOrEqualTo(8));
      expect(timeline.first.tripTitle, isNotNull);
      // Mới nhất trước.
      for (var i = 1; i < timeline.length; i++) {
        expect(
          timeline[i].visitedAt!.isBefore(timeline[i - 1].visitedAt!),
          isTrue,
        );
      }
    });

    test('12 huy hiệu: mở 9, khóa 3 kèm điều kiện', () {
      final badges = passportBadges(
        provinces: visitedProvinceCatalog,
        stamps: 12,
      );
      expect(badges.length, 12);
      expect(badges.where((b) => b.unlocked).length, 9);
      final locked = badges.where((b) => !b.unlocked).toList();
      expect(locked.length, 3);
      expect(
        locked.map((b) => b.condition),
        containsAll([
          'Đi 20 tỉnh',
          'Đi 3 tỉnh miền Tây',
          'Thu thập 30 tem check-in',
        ]),
      );
      // Huy hiệu tính từ dữ liệu: rỗng thì chưa mở cái nào.
      final empty = passportBadges(provinces: const [], stamps: 0);
      expect(empty.where((b) => b.unlocked), isEmpty);
    });
  });

  for (final size in const [Size(320, 700), Size(360, 800), Size(412, 915)]) {
    for (final dark in [false, true]) {
      testWidgets(
        'Passport ${size.width.toInt()}x${size.height.toInt()} '
        '${dark ? 'Dark' : 'Light'}: 3 miền + 12 huy hiệu + bản đồ + timeline, 0 tràn',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final prefs = await _prefs();

          await tester.pumpWidget(_app(prefs, dark: dark));
          await _settle(tester);
          expect(tester.takeException(), isNull);

          // Thống kê 3 miền, tổng khớp 14 tỉnh.
          expect(find.text('Thống kê theo miền'), findsOneWidget);
          for (final region in VietnamRegion.values) {
            expect(
              find.byKey(ValueKey('passport_region_${region.name}')),
              findsOneWidget,
            );
            expect(find.text(region.label), findsOneWidget);
          }
          expect(find.text('5 tỉnh'), findsOneWidget);
          expect(find.text('6 tỉnh'), findsOneWidget);
          expect(find.text('3 tỉnh'), findsOneWidget);
          expect(find.text('14'), findsWidgets);

          // Lưới 12 huy hiệu (cuộn để build hết), đã mở 9/12.
          await _scrollOverviewToEnd(tester);
          await _settle(tester);
          expect(tester.takeException(), isNull);
          // Cuộn ngược lên đầu rồi kiểm từng huy hiệu bằng ensureVisible.
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, 4000),
          );
          await _settle(tester);
          expect(find.text('Huy hiệu thành tích'), findsOneWidget);
          expect(find.text('Đã mở 9/12'), findsOneWidget);
          final badges = passportBadges(
            provinces: visitedProvinceCatalog,
            stamps: 12,
          );
          for (final badge in badges) {
            final finder = find.byKey(ValueKey('passport_badge_${badge.id}'));
            await tester.ensureVisible(finder);
            await tester.pump(const Duration(milliseconds: 200));
            expect(finder, findsOneWidget, reason: badge.id);
            expect(find.text(badge.title), findsOneWidget, reason: badge.id);
            if (!badge.unlocked) {
              expect(
                find.textContaining(badge.condition),
                findsOneWidget,
                reason: badge.id,
              );
            }
          }
          expect(tester.takeException(), isNull);

          // Tab Bản đồ: flutter_map + ghim tỉnh, chạm ghim hiện tên tỉnh.
          await tester.tap(find.text('Bản đồ'));
          await _settle(tester);
          expect(find.byType(FlutterMap), findsOneWidget);
          expect(find.text('14 tỉnh đã đi'), findsOneWidget);
          final marker = find.byKey(const ValueKey('passport_marker_Hà Nội'));
          expect(marker, findsOneWidget);
          await tester.tap(marker, warnIfMissed: false);
          await _settle(tester);
          expect(
            find.byKey(const ValueKey('passport_map_selected')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Tab Timeline: tháng/năm + tên chuyến + địa điểm.
          await tester.tap(find.text('Timeline'));
          await _settle(tester);
          expect(find.text('11/2026'), findsOneWidget);
          expect(find.text('Săn mây Sa Pa'), findsOneWidget);
          expect(find.textContaining('Sa Pa · Lào Cai'), findsOneWidget);
          final scrollable = find.byType(Scrollable).last;
          for (var i = 0; i < 5; i++) {
            await tester.drag(scrollable, const Offset(0, -600));
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(find.text('Tràng An - Ninh Bình'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
