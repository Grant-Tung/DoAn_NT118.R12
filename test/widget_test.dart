import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/localization/app_strings.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/auth/presentation/auth_screen.dart';
import 'package:travelplanner/features/budget/presentation/add_expense_screen.dart';
import 'package:travelplanner/features/checkin/presentation/checkin_screen.dart';
import 'package:travelplanner/features/feed/presentation/feed_screen.dart';
import 'package:travelplanner/features/notifications/presentation/notifications_screen.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/profile/presentation/settings_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:travelplanner/features/trip_detail/presentation/shared_trip_screen.dart';
import 'package:travelplanner/features/trip_detail/presentation/trip_detail_screen.dart';
import 'package:travelplanner/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, SharedPreferences prefs) {
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      locale: const Locale('vi'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
  );
}

void main() {
  testWidgets('TravelPlannerApp renders splash without crashing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const TravelPlannerApp(),
      ),
    );

    expect(find.text('TravelPlanner'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('Core screens render trip, profile, settings and feed correctly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    // 1 & 2. Trip detail của mình: 4 tab, không có Tổng quan / Ngân sách
    await tester.pumpWidget(
      _wrap(const TripDetailScreen(tripId: 'trip_hue_2026'), prefs),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    for (final tab in ['Lịch trình', 'Chi tiêu', 'Kỷ niệm', 'Ghi chú']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Tổng quan'), findsNothing);
    expect(find.text('Ngân sách'), findsNothing);
    expect(
      find.textContaining('9,87 Tr đ', findRichText: true),
      findsOneWidget,
    );

    // 3. Trip được chia sẻ: không tab, 8 nhóm điểm đến
    await tester.pumpWidget(
      _wrap(const SharedTripDetailScreen(tripId: 'trip_hue_2026'), prefs),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Sao chép dạng chữ'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    // 9 (không phải 27 như trước): màn shared trip nay render số điểm
    // đến thật từ dữ liệu — trip Huế mock có 9 hoạt động; con số 27 cũ
    // là dữ liệu hardcode của màn cũ.
    expect(find.text('9 ĐIỂM ĐẾN'), findsOneWidget);

    // 4 & 5 & 9. Profile đơn giản, Settings riêng (không nhãn AI Credits), Notifications
    await tester.pumpWidget(_wrap(const ProfileScreen(), prefs));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Viết bài'), findsOneWidget);
    expect(find.textContaining('Passport'), findsNothing);

    await tester.pumpWidget(_wrap(const SettingsScreen(), prefs));
    await tester.pumpAndSettle();
    for (final group in ['Tài khoản', 'Ứng dụng', 'Dữ liệu', 'Giới thiệu']) {
      expect(find.text(group), findsOneWidget);
    }
    expect(find.text('500'), findsNothing);
    expect(find.text('AI Credits'), findsNothing);

    await tester.pumpWidget(_wrap(const NotificationsScreen(), prefs));
    await tester.pumpAndSettle();
    expect(find.text('Bật ngay'), findsOneWidget);
    // mock đã có dữ liệu thật nên màn hình hiện danh sách thay vì
    // empty state (empty state vẫn còn khi danh sách rỗng).
    expect(find.text('Kim mời bạn vào chuyến "Huế 3N2D"'), findsOneWidget);

    // 7, 8, 13, 14. Check-in bỏ +10 sao, Auth bỏ email, Feed bỏ Đăng bài
    await tester.pumpWidget(_wrap(const CheckinScreen(), prefs));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('+10 sao'), findsNothing);

    await tester.pumpWidget(_wrap(const AuthScreen(), prefs));
    await tester.pumpAndSettle();
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
    expect(find.text('Tiếp tục với Apple'), findsOneWidget);
    expect(find.text('Email'), findsNothing);

    await tester.pumpWidget(_wrap(const FeedScreen(), prefs));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    // Locale vi: tiêu đề bảng tin phải là tiếng Việt, không còn 'Feed'.
    expect(find.text('Bảng tin'), findsOneWidget);
    expect(find.text('Bạn bè'), findsNothing);
    expect(find.text('Đăng bài'), findsNothing);
  });

  test('pickNearestUpcomingOrActiveTrip picks active then nearest upcoming', () {
    Trip mk(String id, DateTime s, DateTime e) => Trip(
      id: id,
      title: id,
      dateRangeLabel: '',
      destinations: const [],
      dayCount: 2,
      budgetLimitVnd: 0,
      inviteCode: '',
      activities: const [],
      expenses: const [],
      members: const [],
      notes: const [],
      memoryLabels: const [],
      startDate: s,
      endDate: e,
    );
    final today = DateTime(2026, 12, 5);
    final past = mk('past', DateTime(2026, 11, 13), DateTime(2026, 11, 15));
    final farFuture = mk('far', DateTime(2026, 12, 20), DateTime(2026, 12, 22));
    final nearFuture = mk('near', DateTime(2026, 12, 7), DateTime(2026, 12, 9));
    final active = mk('active', DateTime(2026, 12, 4), DateTime(2026, 12, 6));

    expect(
      pickNearestUpcomingOrActiveTrip([past, farFuture, nearFuture], now: today)?.id,
      'near',
    );
    expect(
      pickNearestUpcomingOrActiveTrip([past, nearFuture, active], now: today)?.id,
      'active',
    );
    expect(
      pickNearestUpcomingOrActiveTrip([past], now: today)?.id,
      'past',
    );
  });

  testWidgets('Expense & Profile trip flows handle 2 cases properly', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    // Case 1: mở từ trong chuyến đi -> không hiện ô chọn Chuyến đi
    await tester.pumpWidget(
      _wrap(const AddExpenseScreen(tripId: 'trip_hue_2026'), prefs),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Chuyến đi *'), findsNothing);

    // Case 2a: mở từ menu + chung -> hiện ô chọn Chuyến đi * ở đầu form
    await tester.pumpWidget(_wrap(const AddExpenseScreen(), prefs));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Chuyến đi *'), findsOneWidget);

    // Profile hiển thị danh sách chuyến đi ở tab "Chuyến đi"
    // (mock hiện có 3 chuyến: Huế, Đà Nẵng–Hội An, Sa Pa).
    // trips nằm sau tab "Chuyến đi" (mặc định là tab "Bài viết").
    await tester.pumpWidget(_wrap(const ProfileScreen(), prefs));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Chuyến đi của bạn (3)'), findsNothing);
    final tripsChip = find.widgetWithText(ChoiceChip, 'Chuyến đi');
    await tester.ensureVisible(tripsChip);
    await tester.pumpAndSettle();
    await tester.tap(tripsChip);
    await tester.pumpAndSettle();
    expect(find.text('Chuyến đi của bạn (3)'), findsOneWidget);
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);
  });

  testWidgets('AddExpenseScreen shows empty-trip reminder when no trips exist', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tripRepositoryProvider.overrideWithValue(_EmptyTripRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AddExpenseScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có chuyến đi nào'), findsOneWidget);
    expect(find.text('Tạo chuyến đi ngay'), findsOneWidget);
  });
}

class _EmptyTripRepository extends MockTripRepository {
  @override
  Future<List<Trip>> getTrips() async => const [];
}
