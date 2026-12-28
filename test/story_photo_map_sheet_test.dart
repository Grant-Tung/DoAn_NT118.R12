import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';
import 'package:travelplanner/features/map/presentation/map_screen.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/stop_photo.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/shared/widgets/app_image.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TripNotifier cố định cho test: trả danh sách cho trước, không gọi
/// repository (tránh load async đè state).
class _StubTripNotifier extends TripNotifier {
  _StubTripNotifier(this._trips);

  final List<Trip> _trips;

  @override
  List<Trip> build() => _trips;
}

/// Trip Huế với đúng dữ liệu SERVER:
/// ngày 1 có 11 điểm, category của MỌI hoạt động đều là 'Tham quan'
/// (RemoteTripRepository._mapApiTrip đặt cứng) — đúng dữ liệu máy thật
/// ở (sân bay 08:00, Meliá 09:00).
Trip _serverHueTrip() => const Trip(
      id: 'trip_hue_server',
      title: 'Huế 3N2D',
      dateRangeLabel: '13.11 → 15.11.2026',
      destinations: ['Huế'],
      dayCount: 3,
      budgetLimitVnd: 12000000,
      inviteCode: 'HUE3N2',
      activities: [
        TripActivity(
          id: 'd1',
          dayIndex: 1,
          time: '08:00',
          title: 'Cảng hàng không Quốc tế',
          category: 'Tham quan',
          costVnd: 200000,
        ),
        TripActivity(
          id: 'd2',
          dayIndex: 1,
          time: '09:00',
          title: 'Meliá Vinpearl Hue',
          category: 'Tham quan',
          costVnd: 285000,
        ),
        TripActivity(
          id: 'd3',
          dayIndex: 1,
          time: '10:30',
          title: 'Chè Hẻm',
          category: 'Tham quan',
          costVnd: 420000,
        ),
        TripActivity(
          id: 'd4',
          dayIndex: 1,
          time: '11:30',
          title: 'Lăng vua Gia Long',
          category: 'Tham quan',
          costVnd: 1130000,
        ),
        TripActivity(
          id: 'd5',
          dayIndex: 1,
          time: '14:00',
          title: 'Lăng vua Tự Đức',
          category: 'Tham quan',
          costVnd: 1090000,
        ),
        TripActivity(
          id: 'd6',
          dayIndex: 1,
          time: '16:00',
          title: 'Sala Huế – Nhà hàng Chay',
          category: 'Tham quan',
          costVnd: 57000,
        ),
        TripActivity(
          id: 'd7',
          dayIndex: 1,
          time: '17:30',
          title: 'Cung An Định',
          category: 'Tham quan',
          costVnd: 564000,
        ),
        TripActivity(
          id: 'd8',
          dayIndex: 1,
          time: '19:00',
          title: 'Thiên Mụ Pagoda',
          category: 'Tham quan',
          costVnd: 671000,
        ),
        TripActivity(
          id: 'd9',
          dayIndex: 1,
          time: '20:00',
          title: 'Cơm niêu Chạn',
          category: 'Tham quan',
          costVnd: 0,
        ),
        TripActivity(
          id: 'd10',
          dayIndex: 1,
          time: '21:00',
          title: 'Gao Coffee',
          category: 'Tham quan',
          costVnd: 0,
        ),
        TripActivity(
          id: 'd11',
          dayIndex: 1,
          time: '21:30',
          title: 'Ốc triều thủy',
          category: 'Tham quan',
          costVnd: 0,
        ),
        TripActivity(
          id: 'd12',
          dayIndex: 2,
          time: '09:00',
          title: 'Trường Quốc Học Huế',
          category: 'Tham quan',
          costVnd: 0,
        ),
      ],
      expenses: [],
      members: [],
      notes: [],
      memoryLabels: [],
    );

Future<void> _pumpDetail(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tripListProvider.overrideWith(
          () => _StubTripNotifier([_serverHueTrip()]),
        ),
        // Notifier cố định không gọi load() nên trạng thái tải mặc định
        // (true) phải override về false — xem trip_provider.dart.
        tripListLoadingProvider.overrideWith(
          () => TripListLoadingNotifier(false),
        ),
      ],
      child: MaterialApp(home: TripDetailScreen(tripId: 'trip_hue_server')),
    ),
  );
  await tester.pump();
}

Future<void> _pumpMap(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(theme: AppTheme.lightTheme, locale: const Locale('vi'), supportedLocales: AppStrings.supportedLocales, localizationsDelegates: GlobalMaterialLocalizations.delegates, home: const MapScreen()),
    ),
  );
  // Chờ mock provider tải xong (places/foods/trips).
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump();
}

void main() {
  group('photoForStop dùng chung cho cả 2 màn',
      () {
    test('đủ 11 stop ngày 1 server trip Huế map đúng ngữ nghĩa', () {
      const expected = {
        'Cảng hàng không Quốc tế': AppImages.hanoiTrainStreet,
        'Meliá Vinpearl Hue': AppImages.resortPool,
        'Chè Hẻm': AppImages.bunCha,
        'Lăng vua Gia Long': AppImages.hueCitadel,
        'Lăng vua Tự Đức': AppImages.hueCitadel,
        'Sala Huế – Nhà hàng Chay': AppImages.bunCha,
        'Cung An Định': AppImages.hueCitadel,
        'Thiên Mụ Pagoda': AppImages.hueTemple,
        'Cơm niêu Chạn': AppImages.bunCha,
        'Gao Coffee': AppImages.coffee,
        'Ốc triều thủy': AppImages.seafood,
      };
      var i = 0;
      for (final entry in expected.entries) {
        // Category 'Tham quan' như server trả — không được làm lệch map.
        expect(
          photoForStop(entry.key, i++, category: 'Tham quan'),
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('sân bay tuyệt đối không dùng ảnh đồ ăn, Meliá không dùng Cầu Vàng',
        () {
      const foodPhotos = [
        AppImages.bunCha,
        AppImages.pho,
        AppImages.noodle,
        AppImages.seafood,
        AppImages.coffee,
      ];
      final airport = photoForStop(
        'Cảng hàng không Quốc tế',
        0,
        category: 'Tham quan',
      );
      expect(airport, AppImages.hanoiTrainStreet);
      expect(airport, isNot(isIn(foodPhotos)));
      expect(
        photoForStop('Meliá Vinpearl Hue', 1, category: 'Tham quan'),
        isNot(AppImages.goldenBridge),
      );
    });

    test('stop các trip khác: Đại Nội, Chợ Đông Ba, Cầu Vàng, Hội An, biển',
        () {
      expect(photoForStop('Đại Nội Huế', 0), AppImages.hueCitadel);
      expect(photoForStop('Chợ Đông Ba mua quà', 0), AppImages.market);
      expect(photoForStop('Cầu Vàng Bà Nà', 0), AppImages.goldenBridge);
      expect(
        photoForStop('Phố cổ Hội An – thả đèn hoa đăng', 0),
        AppImages.hoiAnLanterns,
      );
      expect(photoForStop('Bãi biển Mỹ Khê', 0), AppImages.daNangBeach);
    });

    test("'đồi chè' là cảnh núi, không phải chè ăn", () {
      expect(
        photoForStop('Săn mây đồi chè Ô Quy Hồ', 0),
        AppImages.mountainClouds,
      );
      expect(
        photoForStop('Săn mây đồi chè Ô Quy Hồ', 0),
        isNot(AppImages.bunCha),
      );
      expect(
        photoForStop('Trekking thung lũng Mường Hoa', 0),
        AppImages.saPaTerraces,
      );
    });

    test('tên không khớp từ khóa thì khớp theo category', () {
      expect(
        photoForStop('Dạo phố & thưởng thức đặc sản', 0,
            category: 'Nhà hàng'),
        AppImages.bunCha,
      );
      expect(
        photoForStop('Nghỉ đêm', 0, category: 'Khách sạn'),
        AppImages.resortPool,
      );
    });

    test('stop lạ không khớp gì -> fallback xoay vòng như cũ', () {
      expect(photoForStop('Trường Quốc Học Huế', 0), AppImages.hueTemple);
      expect(photoForStop('Trường Quốc Học Huế', 1), AppImages.bunCha);
      // Hồi quy: 'ốc' trong 'Quốc' không được khớp thành món ốc.
      expect(
        photoForStop('Trường Quốc Học Huế', 0),
        isNot(AppImages.seafood),
      );
    });
  });

  group('Story mode trip detail hiện ảnh đúng',
      () {
    testWidgets('sân bay -> ảnh phương tiện, Meliá -> resortPool',
        (tester) async {
      await _pumpDetail(tester);
      expect(find.text('Cảng hàng không Quốc tế'), findsOneWidget);
      expect(find.text('Meliá Vinpearl Hue'), findsOneWidget);

      final paths = tester
          .widgetList<AppImage>(find.byType(AppImage))
          .map((w) => w.path)
          .toList();
      // Ảnh đúng phải có mặt trong Story mode ngày 1.
      expect(paths, contains(AppImages.hanoiTrainStreet));
      expect(paths, contains(AppImages.resortPool));
      // Ảnh sai trước đây không được xuất hiện ở trip Huế ngày 1:
      // Cầu Vàng (Meliá), tô phở/tô mì (sân bay).
      expect(paths, isNot(contains(AppImages.goldenBridge)));
      expect(paths, isNot(contains(AppImages.pho)));
      expect(paths, isNot(contains(AppImages.noodle)));
    });
  });

  group('2 món đầu gợi ý map sheet không chung ảnh',
      () {
    test('server không trả image: Kem -> market, Bún chả -> bunCha', () {
      final kem = FoodItem.fromJson({
        'id': 'kem-trang-tien',
        'name': 'Kem Tràng Tiền',
        'city': 'Hà Nội',
      });
      expect(kem.image, AppImages.market);
      final bunCha = FoodItem.fromJson({
        'id': 'bun-cha-74-hang-quat',
        'name': 'Bún chả 74 Hàng Quạt',
        'city': 'Hà Nội',
      });
      expect(bunCha.image, AppImages.bunCha);
      final pho = FoodItem.fromJson({
        'id': 'pho-ha-noi',
        'name': 'Phở Hà Nội',
        'city': 'Hà Nội',
      });
      expect(pho.image, AppImages.pho);
      // 2 món đầu danh sách gợi ý phải khác ảnh nhau.
      expect(kem.image, isNot(bunCha.image));
    });

    test('server có trả image thì giữ nguyên', () {
      final food = FoodItem.fromJson({
        'id': 'kem-trang-tien',
        'name': 'Kem Tràng Tiền',
        'city': 'Hà Nội',
        'image': 'https://example.com/kem.jpg',
      });
      expect(food.image, 'https://example.com/kem.jpg');
    });

    testWidgets('sheet mở rộng: 2 món hiện 2 ảnh khác nhau, khớp ngữ nghĩa',
        (tester) async {
      await _pumpMap(tester);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_up));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Kem Tràng Tiền'), findsOneWidget);
      expect(find.text('Bún chả 74 Hàng Quạt'), findsOneWidget);
      final paths = tester
          .widgetList<AppImage>(find.byType(AppImage))
          .map((w) => w.path)
          .toSet();
      expect(paths, contains(AppImages.market));
      expect(paths, contains(AppImages.bunCha));
    });
  });

  group('header sheet bản đồ mở rộng có đệm dưới status bar', () {
    testWidgets('chip lọc nằm dưới status bar + 8, nội dung cuộn không tràn',
        (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetPadding);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpMap(tester);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_up));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      final statusBar =
          MediaQuery.of(tester.element(find.byType(MapScreen))).padding.top;
      expect(statusBar, 24);

      // Hàng chip lọc nổi trên bản đồ phải nằm dưới status bar + đệm 8.
      final chipsTop =
          tester.getTopLeft(find.byKey(const ValueKey('map_filter_chip_0'))).dy;
      expect(chipsTop, greaterThanOrEqualTo(statusBar + 8));
      // Nội dung sheet vẫn tới được (cuộn được, không bị cắt chết).
      expect(find.text('Gợi ý gần đây'), findsOneWidget);
    });
  });
}
