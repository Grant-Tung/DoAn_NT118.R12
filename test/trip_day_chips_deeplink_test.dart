import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/features/trip_detail/application/trip_provider.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';

/// TripNotifier cố định cho test: trả danh sách cho trước, không gọi
/// repository (tránh load async đè state).
class _StubTripNotifier extends TripNotifier {
  _StubTripNotifier(this._trips);

  final List<Trip> _trips;

  @override
  List<Trip> build() => _trips;
}

Trip _hueTrip() => const Trip(
      id: 'trip_hue_2026',
      title: 'Huế 3N2D 2026',
      dateRangeLabel: '13.11 → 15.11.2026',
      destinations: ['Huế'],
      dayCount: 3,
      budgetLimitVnd: 12000000,
      inviteCode: 'HUE2026',
      activities: [
        TripActivity(
          id: 'a1',
          dayIndex: 1,
          time: '05:30',
          title: 'Cảng hàng không Quốc tế Phú Bài',
          category: 'Di chuyển',
          costVnd: 200000,
        ),
        TripActivity(
          id: 'a2',
          dayIndex: 1,
          time: '08:30',
          title: 'Quán Hương - Bèo',
          category: 'Nhà hàng',
          costVnd: 285000,
        ),
        TripActivity(
          id: 'ax3',
          dayIndex: 1,
          time: '13:00',
          title: 'Điểm dừng thêm 3',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'ax4',
          dayIndex: 1,
          time: '14:00',
          title: 'Điểm dừng thêm 4',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'ax5',
          dayIndex: 1,
          time: '15:00',
          title: 'Điểm dừng thêm 5',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'ax6',
          dayIndex: 1,
          time: '16:00',
          title: 'Điểm dừng thêm 6',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'ax7',
          dayIndex: 1,
          time: '17:00',
          title: 'Điểm dừng thêm 7',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'ax8',
          dayIndex: 1,
          time: '18:00',
          title: 'Điểm dừng thêm 8',
          category: 'Tham quan',
          costVnd: 100000,
        ),
        TripActivity(
          id: 'a3',
          dayIndex: 2,
          time: '09:00',
          title: 'Chợ Đông Ba',
          category: 'Mua sắm',
          costVnd: 150000,
        ),
      ],
      expenses: [],
      members: [],
      notes: [],
      memoryLabels: [],
    );

Future<void> _pumpDetail(
  WidgetTester tester,
  String tripId, {
  List<Trip>? trips,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tripListProvider.overrideWith(
          () => _StubTripNotifier(trips ?? [_hueTrip()]),
        ),
        // Notifier cố định không gọi load() nên trạng thái tải mặc định
        // (true) phải override về false — xem trip_provider.dart.
        tripListLoadingProvider.overrideWith(
          () => TripListLoadingNotifier(false),
        ),
      ],
      child: MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: TripDetailScreen(tripId: tripId),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('Deep link id lạ không mở nhầm trip khác', () {
    testWidgets('id không tồn tại → màn "Không tìm thấy chuyến đi"',
        (tester) async {
      await _pumpDetail(tester, 'c3c04774c0624652a87e3f6a54cefbdb');
      expect(find.text('Không tìm thấy chuyến đi'), findsOneWidget);
      // Không mở nhầm trip Huế (trip đầu tiên trong danh sách).
      expect(find.text('Huế 3N2D 2026'), findsNothing);
    });

    testWidgets('id đúng → mở đúng trip, có chip ngày', (tester) async {
      await _pumpDetail(tester, 'trip_hue_2026');
      expect(find.text('Huế 3N2D 2026'), findsOneWidget);
      expect(find.text('Ngày 1'), findsOneWidget);
      expect(find.text('Ngày 2'), findsOneWidget);
      expect(find.text('Ngày 3'), findsOneWidget);
    });
  });

  group('Chip ngày ghim dưới status bar', () {
    testWidgets('header chip là SliverPersistentHeader pinned',
        (tester) async {
      await _pumpDetail(tester, 'trip_hue_2026');
      final header = tester.widget<SliverPersistentHeader>(
        find.byType(SliverPersistentHeader),
      );
      expect(header.pinned, isTrue);
    });

    testWidgets('cuộn sâu: chip ngày vẫn thấy, nằm dưới status bar',
        (tester) async {
      // Giả lập status bar cao 44 (như iPhone/màn tall).
      tester.view.padding = const FakeViewPadding(top: 44);
      addTearDown(tester.view.resetPadding);
      await _pumpDetail(tester, 'trip_hue_2026');
      expect(find.text('Ngày 1'), findsOneWidget);
      // Đệm status bar thật mà app đọc được (đã chia devicePixelRatio).
      final statusBarTop = MediaQuery.of(
        tester.element(find.byType(CustomScrollView)),
      ).padding.top;
      expect(statusBarTop, greaterThan(0));

      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -900),
      );
      await tester.pump();
      await tester.pump();

      // Chip ghim nên vẫn còn trên màn hình sau khi cuộn.
      expect(find.text('Ngày 1'), findsOneWidget);
      // Mép trên của chip không được chạm/vượt status bar.
      final top = tester.getTopLeft(find.text('Ngày 1')).dy;
      expect(top, greaterThanOrEqualTo(statusBarTop));
    });

    testWidgets('bấm chip Ngày 2 đổi ngày hiển thị', (tester) async {
      await _pumpDetail(tester, 'trip_hue_2026');
      expect(find.text('Chợ Đông Ba'), findsNothing);
      await tester.tap(find.text('Ngày 2'));
      await tester.pump();
      expect(find.text('Chợ Đông Ba'), findsOneWidget);
    });
  });
}
