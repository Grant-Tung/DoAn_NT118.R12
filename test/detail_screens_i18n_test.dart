import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/application/auth_provider.dart';
import 'package:travelplanner/features/auth/data/user_model.dart';
import 'package:travelplanner/features/events/presentation/events_screen.dart';
import 'package:travelplanner/features/explore/application/explore_provider.dart';
import 'package:travelplanner/features/explore/presentation/food_detail_screen.dart';
import 'package:travelplanner/features/explore/presentation/place_detail_screen.dart';
import 'package:travelplanner/features/profile/presentation/public_profile_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Màn detail đa ngôn ngữ.
///
/// - 108 key × 12 locale (33 key gốc + 76 key detail): mọi key phải có
/// bản dịch riêng ở cả 12 locale (không fallback lặng lẽ sang tiếng Anh).
/// - 5 màn detail (place, trip 4 tab + Story mode, profile, food, event):
/// label/nút/tiêu đề section/empty state đổi đúng theo locale; tiền tệ
/// VẪN VND mọi locale (không quy đổi).
/// - Không tràn ở 3 viewport 360×800 / 392×851 / 320×700 với locale de
/// (tiếng Đức dài nhất trong 12 locale) + en.
///
/// KHÔNG dịch (ghi rõ): nội dung dữ liệu — tên địa điểm/món ăn, mô tả
/// địa điểm, nội dung đánh giá của user (không có endpoint/dịch vụ dịch);
/// toast ngắn; câu giải thích dài ở event detail ('Chưa có cách hủy tham
/// gia…') và câu 'Giờ mở cửa…' ở place detail vẫn giữ tiếng Việt.

const _locales = [
  'vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'th', 'id', 'ms', 'pt',
];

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

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

User _adminUser() => const User(
      id: 'u1',
      email: 'admin@demo.local',
      displayName: 'Admin Demo',
      username: 'admin_demo',
      role: 'admin',
    );

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._state);
  final AuthState _state;
  @override
  AuthState build() => _state;
}

/// Notifier explore rỗng (không load mock) để test nhánh không tìm thấy
/// của place/food detail.
class _EmptyExploreNotifier extends ExploreNotifier {
  @override
  ExploreState build() => const ExploreState();
}

/// Bơm 1 màn với locale cho trước (mặc định test là en nên phải set rõ
/// locale vi khi muốn kiểm tra tiếng Việt).
Widget _wrap(Widget child, SharedPreferences prefs, Locale locale) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authProvider.overrideWith(
        () => _FakeAuthNotifier(AuthState(user: _adminUser())),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

final _overflowRe = RegExp(
  r'A RenderFlex overflowed by (\d+) pixels on the (right|bottom)',
);

/// Thu lỗi overflow trong lúc pump/cuộn 1 màn (mẫu overflow_sweep_test).
class _OverflowGuard {
  final List<String> found = [];
  FlutterExceptionHandler? _oldOnError;

  void start() {
    _oldOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final flat = '${details.exceptionAsString()}\n${details.toString()}'
          .replaceAll('\n', ' ')
          .replaceAll(RegExp(r'\s+'), ' ');
      final lines = _overflowRe
          .allMatches(flat)
          .map(
            (m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
                'on the ${m.group(2)}.',
          )
          .toList();
      if (lines.isNotEmpty) {
        found.addAll(lines);
      } else {
        _oldOnError?.call(details);
      }
    };
  }

  void stop(WidgetTester tester, String label) {
    FlutterError.onError = _oldOnError;
    for (var i = 0; i < 10; i++) {
      final e = tester.takeException();
      if (e == null) break;
      final flat = e.toString().replaceAll('\n', ' ');
      found.addAll(
        _overflowRe.allMatches(flat).map(
              (m) => 'A RenderFlex overflowed by ${m.group(1)} pixels '
                  'on the ${m.group(2)}.',
            ),
      );
    }
    expect(
      found,
      isEmpty,
      reason: 'Tràn RenderFlex ở $label:\n${found.join('\n')}',
    );
  }
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Bơm có giới hạn (không pumpAndSettle vô hạn): đủ cho provider mock +
/// ảnh asset, và không treo nếu tile bản đồ mạng chậm.
Future<void> _pumpSettled(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

/// Bấm chữ như sweep: cuộn tới khi thấy rồi mới bấm (tab hero có thể
/// đã trôi khỏi màn hình sau khi cuộn).
Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  if (f.evaluate().isEmpty) return;
  try {
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(f.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
  } catch (_) {}
}

Future<void> _scrollThrough(WidgetTester tester) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 6; i++) {
    try {
      await tester.drag(scrollables.first, const Offset(0, -500));
    } catch (_) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(_loadAppFonts);

  group('AppStrings: độ phủ 177 key × 12 locale', () {
    test('mọi key đều có bản dịch riêng ở cả 12 locale', () {
      for (final code in _locales) {
        for (final key in AppStrings.keys) {
          expect(
            AppStrings.hasTranslation(code, key),
            isTrue,
            reason: 'thiếu bản dịch: locale=$code key=$key',
          );
        }
      }
      expect(AppStrings.keys.length, 177);
    });

    test('locale lạ fallback sang tiếng Anh rồi về key', () {
      expect(AppStrings.translate(const Locale('xx'), 'save'), 'Save');
      expect(
        AppStrings.translate(const Locale('xx'), 'noSuchKey'),
        'noSuchKey',
      );
    });

    test('không key nào đổi tiền tệ (VND giữ nguyên mọi locale)', () {
      // Không ký hiệu ngoại tệ nào được hardcode trong bảng dịch.
      const foreign = ['\$', '€', '£', '¥', '₽', 'USD', 'EUR'];
      for (final code in _locales) {
        for (final key in AppStrings.keys) {
          final value = AppStrings.translate(Locale(code), key);
          for (final symbol in foreign) {
            expect(
              value.contains(symbol),
              isFalse,
              reason: 'key=$key locale=$code chứa $symbol: $value',
            );
          }
        }
      }
    });

    test('bản dịch mẫu en/vi/de cho nhãn detail', () {
      const t = AppStrings.translate;
      expect(t(const Locale('en'), 'tabItinerary'), 'Itinerary');
      expect(t(const Locale('vi'), 'tabItinerary'), 'Lịch trình');
      expect(t(const Locale('de'), 'tabItinerary'), 'Reiseplan');
      expect(t(const Locale('en'), 'placeDetailTitle'), 'Place details');
      expect(t(const Locale('vi'), 'placeDetailTitle'), 'Chi tiết địa điểm');
      expect(t(const Locale('de'), 'settlement'), 'Abrechnung & Erinnerungen');
      expect(t(const Locale('en'), 'dayNumber').replaceFirst('{n}', '1'), 'DAY 1');
      expect(t(const Locale('vi'), 'dayNumber').replaceFirst('{n}', '1'), 'NGÀY 1');
      expect(t(const Locale('de'), 'dayChip').replaceFirst('{n}', '2'), 'Tag 2');
      expect(t(const Locale('en'), 'attendeesLine')
          .replaceFirst('{going}', '0')
          .replaceFirst('{interested}', '0'), '0 going · 0 interested');
    });
  });

  group('Detail đổi label theo locale', () {
    testWidgets('trip detail: 4 tab + lịch trình gọn + popular đổi en/vi',
        (tester) async {
      final prefs = await _mockPrefs();

      await tester.pumpWidget(_wrap(
        const TripDetailScreen(tripId: 'trip_hue_2026'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      for (final tab in ['Itinerary', 'Expenses', 'Memories', 'Notes']) {
        expect(find.text(tab), findsOneWidget);
      }
      // Không còn toggle Câu chuyện/Lịch trình gọn: mặc định danh
      // sách gọn.
      expect(find.text('Story'), findsNothing);
      expect(find.text('Compact itinerary'), findsNothing);
      expect(find.text('DAY 1'), findsOneWidget);
      expect(find.text('Popular nearby'), findsOneWidget);
      expect(find.text('Lịch trình'), findsNothing);

      await tester.pumpWidget(_wrap(
        const TripDetailScreen(tripId: 'trip_hue_2026'),
        prefs,
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      for (final tab in ['Lịch trình', 'Chi tiêu', 'Kỷ niệm', 'Ghi chú']) {
        expect(find.text(tab), findsOneWidget);
      }
      expect(find.text('Câu chuyện'), findsNothing);
      expect(find.text('Lịch trình gọn'), findsNothing);
      expect(find.text('Thêm điểm dừng'), findsOneWidget);
      expect(find.text('NGÀY 1'), findsOneWidget);
      expect(find.text('Mọi người hay đến'), findsOneWidget);
      expect(find.text('Itinerary'), findsNothing);
    });

    testWidgets('trip detail tab Chi tiêu: nút + quyết toán + tiền VND',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(
        const TripDetailScreen(tripId: 'trip_hue_2026'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      await _tapText(tester, 'Expenses');
      await _pumpSettled(tester);
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.text('Who pays whom'), findsOneWidget);
      // Tiền vẫn VND: dòng '… VND/person', không $/€/USD.
      expect(find.textContaining('VND/person'), findsOneWidget);
      expect(find.textContaining('USD'), findsNothing);
      expect(find.textContaining('€'), findsNothing);
    });

    testWidgets('place detail: section + review đổi en/vi', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(
        const PlaceDetailScreen(placeId: 'p_hanoi_1'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Tours & Activities'), findsOneWidget);
      expect(find.text('Reviews'), findsOneWidget);
      expect(find.text('Write a review'), findsOneWidget);
      expect(find.text('See details'), findsOneWidget);
      expect(find.text('Tour & Hoạt động'), findsNothing);

      await tester.pumpWidget(_wrap(
        const PlaceDetailScreen(placeId: 'p_hanoi_1'),
        prefs,
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Tour & Hoạt động'), findsOneWidget);
      expect(find.text('Đánh giá'), findsOneWidget);
      expect(find.text('Viết đánh giá'), findsOneWidget);
      expect(find.text('Xem chi tiết'), findsOneWidget);
    });

    testWidgets('place/food không tìm thấy: màn lỗi đổi en/vi/de',
        (tester) async {
      // Override exploreProvider bằng notifier rỗng để đi đúng nhánh
      // `place == null` / `food == null` (mặc định mock fallback về item
      // đầu khi id lạ nên không tới được nhánh này).
      final prefs = await _mockPrefs();
      Widget wrapEmpty(Widget child, Locale locale) {
        return ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authProvider.overrideWith(
              () => _FakeAuthNotifier(AuthState(user: _adminUser())),
            ),
            exploreProvider.overrideWith(_EmptyExploreNotifier.new),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: locale,
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: child,
          ),
        );
      }

      await tester.pumpWidget(wrapEmpty(
        const PlaceDetailScreen(placeId: 'no-such-place'),
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Place details'), findsOneWidget);
      expect(find.text('Place not found'), findsOneWidget);

      await tester.pumpWidget(wrapEmpty(
        const PlaceDetailScreen(placeId: 'no-such-place'),
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Chi tiết địa điểm'), findsOneWidget);
      expect(find.text('Không tìm thấy địa điểm'), findsOneWidget);

      await tester.pumpWidget(wrapEmpty(
        const FoodDetailScreen(foodId: 'no-such-food'),
        const Locale('de'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Spezialität'), findsOneWidget);
      expect(find.text('Gericht nicht gefunden'), findsOneWidget);
    });

    testWidgets('food detail: section + thanh đáy đổi en/vi', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(
        const FoodDetailScreen(foodId: 'f_hn_1'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      // Thanh đáy luôn hiện; các section nằm dưới hero/menu nên cuộn tới.
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Add to trip'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Main ingredients'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Main ingredients'), findsOneWidget);
      expect(find.text('How to enjoy'), findsOneWidget);
      expect(find.text('Regional variations'), findsOneWidget);
      expect(find.text('Nguyên liệu chính'), findsNothing);

      await tester.pumpWidget(_wrap(
        const FoodDetailScreen(foodId: 'f_hn_1'),
        prefs,
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Lưu'), findsOneWidget);
      expect(find.text('Thêm vào chuyến đi'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Nguyên liệu chính'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nguyên liệu chính'), findsOneWidget);
      expect(find.text('Cách thưởng thức'), findsOneWidget);
      expect(find.text('Biến thể vùng miền'), findsOneWidget);
    });

    testWidgets('profile detail: 3 stat đổi en/vi', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(
        const PublicProfileScreen(userId: 'u1'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Trips'), findsWidgets);
      expect(find.text('Reviews'), findsOneWidget);
      expect(find.text('Kim Đi Đâu'), findsOneWidget,
          reason: 'tên user là dữ liệu, không dịch');

      await tester.pumpWidget(_wrap(
        const PublicProfileScreen(userId: 'u1'),
        prefs,
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      expect(find.text('Chuyến đi'), findsWidgets);
      expect(find.text('Đánh giá'), findsOneWidget);
    });

    testWidgets('event detail: nút + số người đổi en/vi', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(
        const EventDetailScreen(eventId: 'ev_mock_1'),
        prefs,
        const Locale('en'),
      ));
      await _pumpSettled(tester);
      // Hero ảnh đẩy số người/nút xuống dưới fold ở viewport mặc định.
      await tester.scrollUntilVisible(
        find.text('0 going · 0 interested'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('0 going · 0 interested'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Join'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Join'), findsOneWidget);
      expect(find.text('Interested'), findsOneWidget);
      expect(find.text('Tham gia'), findsNothing);

      await tester.pumpWidget(_wrap(
        const EventDetailScreen(eventId: 'ev_mock_1'),
        prefs,
        const Locale('vi'),
      ));
      await _pumpSettled(tester);
      await tester.scrollUntilVisible(
        find.text('0 người tham gia · 0 người quan tâm'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('0 người tham gia · 0 người quan tâm'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Tham gia'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Tham gia'), findsOneWidget);
      expect(find.text('Quan tâm'), findsOneWidget);
    });
  });

  group('Detail không tràn ở 3 viewport (locale de dài nhất + en)', () {
    for (final size in const [
      Size(360, 800),
      Size(392, 851),
      Size(320, 700),
    ]) {
      testWidgets('de ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await _setViewport(tester, size);
        final prefs = await _mockPrefs();
        final guard = _OverflowGuard();
        const locale = Locale('de');

        // Trip detail: tab Lịch trình 2 chế độ + 4 tab.
        guard.start();
        await tester.pumpWidget(_wrap(
          const TripDetailScreen(tripId: 'trip_hue_2026'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _tapText(tester, 'Kompakter Reiseplan');
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _tapText(tester, 'Story');
        await _pumpSettled(tester);
        await _tapText(tester, 'Ausgaben');
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _tapText(tester, 'Erinnerungen');
        await _pumpSettled(tester);
        await _tapText(tester, 'Notizen');
        await _pumpSettled(tester);
        guard.stop(tester, 'TripDetail de $size');

        // Place detail: cuộn hết + mở sheet Lưu/thêm + form đánh giá.
        guard.start();
        await tester.pumpWidget(_wrap(
          const PlaceDetailScreen(placeId: 'p_hanoi_1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _tapText(tester, 'Bewertung schreiben');
        await _pumpSettled(tester);
        // Không pageBack(): sheet đóng khi pump màn tiếp theo; guard vẫn
        // bắt tràn trong lúc sheet mở.
        guard.stop(tester, 'PlaceDetail de $size');

        // Food detail.
        guard.start();
        await tester.pumpWidget(_wrap(
          const FoodDetailScreen(foodId: 'f_hn_1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        guard.stop(tester, 'FoodDetail de $size');

        // Profile detail.
        guard.start();
        await tester.pumpWidget(_wrap(
          const PublicProfileScreen(userId: 'u1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        guard.stop(tester, 'PublicProfile de $size');

        // Event detail.
        guard.start();
        await tester.pumpWidget(_wrap(
          const EventDetailScreen(eventId: 'ev_mock_1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        guard.stop(tester, 'EventDetail de $size');
      });

      testWidgets('en ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await _setViewport(tester, size);
        final prefs = await _mockPrefs();
        final guard = _OverflowGuard();
        const locale = Locale('en');

        guard.start();
        await tester.pumpWidget(_wrap(
          const TripDetailScreen(tripId: 'trip_hue_2026'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        await _tapText(tester, 'Expenses');
        await _pumpSettled(tester);
        await _tapText(tester, 'Memories');
        await _pumpSettled(tester);
        await _tapText(tester, 'Notes');
        await _pumpSettled(tester);
        guard.stop(tester, 'TripDetail en $size');

        guard.start();
        await tester.pumpWidget(_wrap(
          const PlaceDetailScreen(placeId: 'p_hanoi_1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        await _scrollThrough(tester);
        guard.stop(tester, 'PlaceDetail en $size');

        guard.start();
        await tester.pumpWidget(_wrap(
          const EventDetailScreen(eventId: 'ev_mock_1'),
          prefs,
          locale,
        ));
        await _pumpSettled(tester);
        guard.stop(tester, 'EventDetail en $size');
      });
    }
  });
}
