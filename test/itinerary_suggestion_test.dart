import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';
import 'package:travelplanner/features/explore/presentation/explore_screen.dart';
import 'package:travelplanner/features/trip_detail/application/itinerary_suggestion.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:travelplanner/features/trip_detail/presentation/ai_trip_screen.dart';

/// Đề xuất lộ trình theo ngày:
/// - Generator thuần: đủ ngày x 4 mốc, chỉ item đúng thành phố, không
///   lặp khi dữ liệu đủ, tổng/ngày tăng dần theo ngân sách và quanh
///   mức đã chọn, variant khác nhau cho tổ hợp khác.
/// - Widget flow: form mặc định Đà Lạt 3 ngày -> tạo -> tab Ngày 1..3
///   -> đổi gợi ý đổi nội dung -> lưu thành chuyến đi, chuyến mới có
///   trong getTrips và mở được chi tiết; không tràn ở 320x700 (dark).
/// - Lối vào: chip "Gợi ý lộ trình" trên Explore mở /ai-trip.

const _defaultInterests = {'Ẩm thực', 'Sống ảo'};

ItinerarySuggestion _suggest({
  String city = 'Đà Lạt',
  int days = 3,
  Set<String> interests = _defaultInterests,
  int budget = 1200000,
  int variant = 0,
}) => generateItinerarySuggestion(
  city: city,
  days: days,
  interests: interests,
  budgetPerDayVnd: budget,
  variant: variant,
);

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

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Router tối thiểu: /ai-trip thật, chi tiết chuyến/địa điểm/quán là
/// màn stub đọc tripListProvider để chứng minh chuyến mới mở được.
Widget _app(
  ProviderContainer container, {
  String initialLocation = '/ai-trip',
  ThemeData? theme,
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: '/ai-trip', builder: (_, _) => const AiTripScreen()),
      GoRoute(path: '/explore', builder: (_, _) => const ExploreScreen()),
      GoRoute(
        path: '/trips/:id',
        builder: (_, state) {
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              final trips = ref.watch(tripListProvider);
              final trip = trips.where((t) => t.id == id).firstOrNull;
              return Scaffold(
                appBar: AppBar(title: const Text('Chi tiết chuyến đi')),
                body: Text(
                  trip == null
                      ? 'Không thấy chuyến $id'
                      : '${trip.title} · ${trip.activities.length} hoạt động',
                ),
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/place/:id',
        builder: (_, state) => Scaffold(
          appBar: AppBar(title: const Text('Chi tiết địa điểm')),
          body: Text('place:${state.pathParameters['id']}'),
        ),
      ),
      GoRoute(
        path: '/food/:id',
        builder: (_, state) => Scaffold(
          appBar: AppBar(title: const Text('Chi tiết quán')),
          body: Text('food:${state.pathParameters['id']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      theme: theme ?? AppTheme.lightTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  );
}

Future<ProviderContainer> _container(MockTripRepository repo) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      tripRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

void main() {
  setUpAll(_loadAppFonts);

  group('generator gợi ý lộ trình', () {
    test('mặc định Đà Lạt 3 ngày: đủ 3 ngày x 4 mốc đúng khung giờ', () {
      final suggestion = _suggest();
      expect(suggestion.days, hasLength(3));
      for (final day in suggestion.days) {
        expect(day.stops, hasLength(4));
        expect(day.stops.map((s) => '${s.slotLabel} ${s.timeLabel}').toList(), [
          'Sáng 08:00',
          'Trưa 12:00',
          'Chiều 15:00',
          'Tối 19:00',
        ]);
        // Sáng/Chiều là địa điểm, Trưa/Tối là quán ăn.
        expect(day.stops[0].isFood, isFalse);
        expect(day.stops[1].isFood, isTrue);
        expect(day.stops[2].isFood, isFalse);
        expect(day.stops[3].isFood, isTrue);
      }
    });

    test('mọi thành phố x 1-5 ngày: chỉ item đúng thành phố, không lặp '
        'trong ngày và không lặp toàn lộ trình khi dữ liệu đủ', () {
      for (final city in MockCatalog.cities) {
        for (var days = 1; days <= 5; days++) {
          final suggestion = _suggest(city: city, days: days);
          expect(suggestion.days, hasLength(days), reason: '$city $days');
          for (final day in suggestion.days) {
            expect(day.stops, hasLength(4));
            expect(
              day.stops.map((s) => s.itemId).toSet(),
              hasLength(4),
              reason: '$city ngày ${day.dayIndex} lặp item trong ngày',
            );
            for (final stop in day.stops) {
              expect(stop.city, city, reason: '${stop.itemId} sai thành phố');
            }
          }
          // 3 ngày cần 6 địa điểm + 6 quán, pool mỗi thành phố đủ
          // (9-10 địa điểm, 7 quán) nên không mục nào được lặp.
          if (days <= 3) {
            final ids = suggestion.allStops.map((s) => s.itemId).toList();
            expect(
              ids.toSet(),
              hasLength(ids.length),
              reason: '$city $days ngày bị lặp item: $ids',
            );
          }
        }
      }
    });

    test('tối ưu tiên quán Ăn đêm khi thành phố còn quán ăn đêm', () {
      for (final city in MockCatalog.cities) {
        final nightCount = MockCatalog.foodsByCity(city)
            .where((f) => f.tags.contains('Ăn đêm'))
            .length;
        final suggestion = _suggest(city: city, days: 3);
        final nightDinners = suggestion.days
            .map((d) => d.stops[3].food!)
            .where((f) => f.tags.contains('Ăn đêm'))
            .length;
        expect(
          nightDinners,
          nightCount >= 3 ? 3 : nightCount,
          reason: '$city có $nightCount quán ăn đêm',
        );
      }
    });

    test('tổng/ngày tăng dần theo 3 mức ngân sách và quanh mức đã chọn', () {
      for (final city in MockCatalog.cities) {
        final averages = <double>[];
        for (final option in itineraryBudgetOptions) {
          final suggestion = _suggest(city: city, budget: option.perDayVnd);
          for (final day in suggestion.days) {
            expect(
              day.totalCostVnd,
              greaterThanOrEqualTo((option.perDayVnd * 0.6).round()),
              reason: '$city ${option.label} ngày ${day.dayIndex} quá thấp',
            );
            expect(
              day.totalCostVnd,
              lessThanOrEqualTo((option.perDayVnd * 1.3).round()),
              reason: '$city ${option.label} ngày ${day.dayIndex} vượt mức',
            );
          }
          averages.add(suggestion.totalCostVnd / suggestion.dayCount);
          // Chi phí quán luôn nằm trong khoảng giá thật của quán.
          for (final stop in suggestion.allStops.where((s) => s.isFood)) {
            expect(
              stop.estimatedCostVnd,
              inInclusiveRange(stop.food!.priceMinVnd, stop.food!.priceMaxVnd),
              reason: '${stop.itemId} ngoài khoảng giá thật',
            );
          }
        }
        expect(averages[0], lessThan(averages[1]), reason: city);
        expect(averages[1], lessThan(averages[2]), reason: city);
      }
    });

    test('variant 0 và 1 cho tổ hợp khác, cùng variant thì deterministic', () {
      final v0 = _suggest(variant: 0);
      final v1 = _suggest(variant: 1);
      final v0Again = _suggest(variant: 0);
      expect(
        v1.allStops.map((s) => s.itemId).toList(),
        isNot(v0.allStops.map((s) => s.itemId).toList()),
      );
      expect(
        v0Again.allStops.map((s) => s.itemId).toList(),
        v0.allStops.map((s) => s.itemId).toList(),
      );
      expect(v0Again.totalCostVnd, v0.totalCostVnd);
    });

    test('sở thích Thiên nhiên kéo địa điểm thiên nhiên lên trước', () {
      final nature = _suggest(interests: {'Thiên nhiên'});
      final placeStops = nature.allStops.where((s) => !s.isFood).toList();
      final natureCount = placeStops
          .where((s) => s.place!.category == 'Thiên nhiên')
          .length;
      // Đà Lạt có 3 địa điểm Thiên nhiên trong catalog.
      expect(natureCount, 3);
      expect(placeStops.first.place!.category, 'Thiên nhiên');
    });
  });

  group('lưu gợi ý thành chuyến đi (MockTripRepository)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('createSuggestedTrip lưu local, getTrips thấy chuyến mới', () async {
      final suggestion = _suggest();
      final repo = MockTripRepository();
      final trip = await repo.createSuggestedTrip(
        title: 'Gợi ý Đà Lạt 3 ngày',
        city: suggestion.city,
        dayCount: suggestion.dayCount,
        budgetLimitVnd: suggestion.budgetPerDayVnd * suggestion.dayCount,
        activities: suggestion.toTripActivities(),
      );

      expect(trip.id, startsWith('usr_'));
      expect(trip.destinations, ['Đà Lạt']);
      expect(trip.dayCount, 3);
      expect(trip.budgetLimitVnd, 3600000);
      expect(trip.activities, hasLength(12));
      expect(
        trip.activities.map((a) => a.title).toList(),
        suggestion.allStops.map((s) => s.title).toList(),
      );
      expect(
        trip.activities.map((a) => a.costVnd).toList(),
        suggestion.allStops.map((s) => s.estimatedCostVnd).toList(),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocalDemoStore.tripsKey), contains(trip.id));

      // Instance mới như mở lại app vẫn thấy chuyến, đứng đầu danh sách.
      final reloaded = await MockTripRepository().getTrips();
      expect(reloaded.first.id, trip.id);
      expect(reloaded.first.activities, hasLength(12));
    });
  });

  group('widget flow gợi ý lộ trình', () {
    testWidgets('tạo mặc định -> đổi gợi ý -> lưu thành chuyến đi', (
      tester,
    ) async {
      _setSize(tester, const Size(360, 800));
      final repo = MockTripRepository();
      final container = await _container(repo);
      await tester.pumpWidget(_app(container));
      await _pumpFrames(tester, 2);

      // Form mặc định: Đà Lạt, 3 ngày, ngân sách Vừa phải.
      expect(find.text('Gợi ý lộ trình'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_trip_city_Đà Lạt')), findsOneWidget);
      expect(find.text('Tạo lộ trình gợi ý'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final expectedV0 = _suggest(variant: 0);
      final expectedV1 = _suggest(variant: 1);

      await tester.tap(find.byKey(const ValueKey('ai_trip_generate')));
      await tester.pump();
      // Loading đơn giản: spinner + chữ, không skeleton/delay giả —
      // chỉ qua một frame rồi có kết quả ngay.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Đang tạo lịch trình gợi ý...'), findsWidgets);
      await tester.pump();
      await tester.pump();

      // Kết quả: header tổng quan + tab Ngày 1..3 + timeline ngày 1.
      expect(find.textContaining('Đà Lạt · 3 ngày · Ước tính'), findsOneWidget);
      for (var d = 1; d <= 3; d++) {
        expect(find.text('Ngày $d'), findsWidgets);
      }
      for (final time in ['08:00', '12:00', '15:00', '19:00']) {
        expect(find.text(time), findsOneWidget);
      }
      for (final stop in expectedV0.days[0].stops) {
        expect(find.text(stop.title), findsWidgets, reason: stop.itemId);
      }
      expect(tester.takeException(), isNull);

      // Chạm mốc đầu tiên mở chi tiết địa điểm rồi quay lại kết quả.
      final firstStop = expectedV0.days[0].stops.first;
      await tester.ensureVisible(
        find.byKey(ValueKey('suggested_stop_${firstStop.itemId}')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find.byKey(ValueKey('suggested_stop_${firstStop.itemId}')),
      );
      await _pumpFrames(tester, 2);
      expect(find.text('place:${firstStop.itemId}'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await _pumpFrames(tester, 2);
      expect(find.textContaining('Đà Lạt · 3 ngày · Ước tính'), findsOneWidget);

      // Tab Ngày 2 hiện đúng mốc của ngày 2.
      await tester.tap(find.byKey(const ValueKey('ai_trip_day_tab_2')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(expectedV0.days[1].stops.first.title), findsWidgets);

      // Đổi gợi ý: phương án 2, nội dung ngày 1 đổi theo variant 1.
      await tester.tap(find.byKey(const ValueKey('ai_trip_change')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Phương án 2'), findsOneWidget);
      for (final stop in expectedV1.days[0].stops) {
        expect(find.text(stop.title), findsWidgets, reason: stop.itemId);
      }

      // Lưu thành chuyến đi -> mở thẳng chi tiết chuyến mới.
      await tester.tap(find.byKey(const ValueKey('ai_trip_save')));
      await _pumpFrames(tester, 4);
      expect(find.text('Chi tiết chuyến đi'), findsOneWidget);
      expect(find.text('Gợi ý Đà Lạt 3 ngày · 12 hoạt động'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Chuyến mới có thật trong getTrips của MockTripRepository.
      final trips = await tester.runAsync(() => repo.getTrips());
      final saved = trips!.where((t) => t.title == 'Gợi ý Đà Lạt 3 ngày');
      expect(saved, hasLength(1));
      expect(saved.single.id, startsWith('usr_'));
      expect(saved.single.activities, hasLength(12));
      expect(
        saved.single.activities.map((a) => a.title).toList(),
        expectedV1.allStops.map((s) => s.title).toList(),
      );

      // Toast "Đã lưu thành chuyến đi" tự tắt sau 2 giây.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('không tràn ở 320x700 dark mode, sửa lựa chọn về form', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 700));
      final repo = MockTripRepository();
      final container = await _container(repo);
      await tester.pumpWidget(_app(container, theme: AppTheme.darkTheme));
      await _pumpFrames(tester, 2);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('ai_trip_generate')));
      // Không delay giả: loading qua một frame là có kết quả.
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Đà Lạt · 3 ngày · Ước tính'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('ai_trip_day_tab_3')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      // Đường quay lại sửa form giữ nguyên lựa chọn mặc định.
      await tester.tap(find.byKey(const ValueKey('ai_trip_edit')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tạo lộ trình gợi ý'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_trip_city_Đà Lạt')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chip Gợi ý lộ trình trên Explore mở /ai-trip', (tester) async {
      _setSize(tester, const Size(360, 800));
      final repo = MockTripRepository();
      final container = await _container(repo);
      await tester.pumpWidget(_app(container, initialLocation: '/explore'));
      await _pumpFrames(tester, 6);

      expect(find.text('Ăn gì tối nay?'), findsOneWidget);
      expect(find.text('Gợi ý lộ trình'), findsOneWidget);
      await tester.tap(find.text('Gợi ý lộ trình'));
      await _pumpFrames(tester, 3);
      expect(find.text('Tạo lộ trình gợi ý'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
