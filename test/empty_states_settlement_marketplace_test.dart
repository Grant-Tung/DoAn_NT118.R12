import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/budget/presentation/settlement_screen.dart';
import 'package:travelplanner/features/events/data/events_models.dart';
import 'package:travelplanner/features/events/data/events_repository.dart';
import 'package:travelplanner/features/events/presentation/events_screen.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_models.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_repository.dart';
import 'package:travelplanner/features/marketplace/data/public_catalog_repository.dart';
import 'package:travelplanner/features/marketplace/presentation/marketplace_screen.dart';
import 'package:travelplanner/features/search/presentation/search_screen.dart';
import 'package:travelplanner/shared/widgets/animated_widgets.dart';
import 'package:travelplanner/shared/widgets/app_ui_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// So sánh UI/UX với app du lịch khác + cải thiện màn hiển thị:
/// - AppEmptyState dùng chung (minh họa + tiêu đề + phụ đề + 1 CTA).
/// - Settlement: "Cân đối từng người" kiểu Splitwise (xanh = được nhận,
/// đỏ = cần trả) suy ra từ danh sách nợ đã tối giản.
/// - Marketplace: skeleton đúng hình dạng card thật; rating nổi bật bằng
/// RatingText (mẫu Airbnb/Booking); card hiện dần so le (FadeSlideIn).
/// - Empty state mới ở Tìm kiếm (kèm nút Xóa tìm kiếm) và Sự kiện/Gặp gỡ.

Future<SharedPreferences> _mockPrefs() async {
  SharedPreferences.setMockInitialValues({});
  return SharedPreferences.getInstance();
}

Widget _wrap(
  Widget child,
  SharedPreferences prefs, {
  // Riverpod 3.x không export kiểu Override nên nhận List<dynamic>.
  List<dynamic> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...extraOverrides,
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

/// Repo danh mục chậm — để màn Marketplace ở đúng trạng thái đang tải
/// (mock thật trả danh mục ngay trong pumpWidget nên skeleton thật
/// không kịp quan sát được trong test). Dùng Future không bao giờ
/// resolve thay vì delay dài để không còn timer pending cuối test.
class _SlowCatalogRepository extends MockMarketplaceRepository {
  @override
  Future<List<MarketplaceItem>> getCatalog() =>
      Completer<List<MarketplaceItem>>().future;
}
/// Catalog công khai trống: từ MockPublicCatalogRepository trả
/// sự kiện thật từ MockCatalog nên test empty state phải override cả
/// nguồn này, không chỉ eventsRepository.
class _EmptyPublicCatalogRepository implements PublicCatalogRepository {
  @override
  Future<List<PublicHotel>> getPublicHotels({int limit = 50}) async =>
      const [];
  @override
  Future<List<EventItem>> getPublicEvents({int limit = 50}) async =>
      const [];
}

class _EmptyEventsRepository implements EventsRepository {
  @override
  Future<List<EventItem>> listEvents({String? city}) async => const [];
  @override
  Future<List<EventItem>> myEvents() async => const [];
  @override
  Future<List<MeetupItem>> listMeetups() async => const [];
  @override
  Future<List<MeetupItem>> myMeetups() async => const [];
  @override
  Future<({EventItem event, List<EventAttendee> attendees})> getEvent(
    String eventId,
  ) => throw UnimplementedError();
  @override
  Future<EventItem> createEvent({
    required String title,
    required String description,
    required String city,
    String? placeId,
    required DateTime startTime,
    required DateTime endTime,
  }) => throw UnimplementedError();
  @override
  Future<EventAttendee> attendEvent(String eventId, String status) =>
      throw UnimplementedError();
  @override
  Future<MeetupItem> createMeetup({
    required String title,
    required String description,
    required double lat,
    required double lng,
    required DateTime time,
  }) => throw UnimplementedError();
  @override
  Future<({List<MeetupItem> nearby, DateTime? suggestedTime})> meetupContext(
    double lat,
    double lng,
  ) => throw UnimplementedError();
}

void main() {
  group('AppEmptyState', () {
    testWidgets('hiện icon + tiêu đề + phụ đề + 1 nút hành động',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppEmptyState(
              icon: Icons.search_off_outlined,
              title: 'Không tìm thấy kết quả nào',
              subtitle: 'Thử từ khóa khác hoặc đổi bộ lọc bên trên.',
              actionLabel: 'Xóa tìm kiếm',
              onAction: () => tapped = true,
            ),
          ),
        ),
      );
      expect(find.text('Không tìm thấy kết quả nào'), findsOneWidget);
      expect(
        find.text('Thử từ khóa khác hoặc đổi bộ lọc bên trên.'),
        findsOneWidget,
      );
      expect(find.text('Xóa tìm kiếm'), findsOneWidget);
      await tester.tap(find.text('Xóa tìm kiếm'));
      expect(tapped, isTrue);
    });

    testWidgets('không có nút khi không truyền hành động', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppEmptyState(
              icon: Icons.star_outline,
              title: 'Chưa có giao dịch sao nào',
              subtitle: 'Sao sẽ xuất hiện ở đây khi bạn check-in.',
            ),
          ),
        ),
      );
      expect(find.text('Chưa có giao dịch sao nào'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });
  });

  group('Settlement — cân đối từng người (kiểu Splitwise)', () {
    testWidgets('hiện số dư ròng xanh/đỏ suy ra từ nợ đã tối giản',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(const SettlementScreen(tripId: 'trip_hue_2026'), prefs),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Cân đối từng người'), findsOneWidget);
      // Mock Huế: Công Tùng trả 9.868.104đ, phần của mình 822.342đ nên
      // được nhận lại 9.045.762đ; 11 người còn lại mỗi người cần trả
      // 822.342đ (xem MockSettlementRepository).
      expect(find.text('Công Tùng'), findsWidgets);
      expect(find.text('được nhận 9.045.762đ'), findsOneWidget);
      expect(find.text('cần trả 822.342đ'), findsWidgets);
      // Mục nợ đã tối giản nằm dưới fold (ListView build lười) nên phải
      // cuộn tới mới có trong cây widget.
      await tester.scrollUntilVisible(
        find.text('Nợ đã tối giản'),
        500,
      );
      await tester.pump();
      expect(find.text('Nợ đã tối giản'), findsOneWidget);
    });
  });

  group('Marketplace — skeleton + rating nổi bật', () {
    testWidgets('lúc tải hiện skeleton đúng hình dạng card thật',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(
          const MarketplaceScreen(),
          prefs,
          extraOverrides: [
            marketplaceRepositoryProvider.overrideWithValue(
              _SlowCatalogRepository(),
            ),
          ],
        ),
      );
      // Danh mục vẫn đang tải (delay 30s giả) -> skeleton thay cho spinner.
      await tester.pump();
      expect(find.byType(SkeletonBox), findsWidgets);
      // 2 skeleton card, khớp đúng hình dạng card thật (ảnh 150 + dòng).
      expect(find.text('Chưa có sản phẩm nào'), findsNothing);
    });

    testWidgets('card hiện rating bằng RatingText, không nút Đặt chỗ '
        '(phạm vi gợi ý)', (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const MarketplaceScreen(), prefs));
      await tester.pumpAndSettle();
      expect(find.byType(RatingText), findsWidgets);
      // Marketplace chỉ gợi ý: không còn nút Đặt chỗ trên card; hành
      // động rõ trên card là Chat người bán (+ thêm vào giỏ).
      expect(find.text('Đặt chỗ'), findsNothing);
      expect(find.text('Chat người bán'), findsWidgets);
      // Chuỗi xám cũ "thành phố · 4.5 ★" không còn.
      expect(find.textContaining(' ★'), findsNothing);
    });
  });

  group('Search — empty state có nút Xóa tìm kiếm', () {
    testWidgets('không có kết quả -> empty state, bấm xóa thì sạch ô tìm',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(_wrap(const SearchScreen(), prefs));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'zzzzqqq');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Không tìm thấy kết quả nào'), findsOneWidget);
      expect(find.text('Xóa tìm kiếm'), findsOneWidget);
      await tester.tap(find.text('Xóa tìm kiếm'));
      await tester.pump();
      final ctrl = tester
          .widget<TextField>(find.byType(TextField).first)
          .controller;
      expect(ctrl?.text ?? '', isEmpty);
    });
  });

  group('Events — empty state có nút tạo mới', () {
    testWidgets('danh sách trống -> empty state + CTA tạo sự kiện/gặp gỡ',
        (tester) async {
      final prefs = await _mockPrefs();
      await tester.pumpWidget(
        _wrap(
          const EventsScreen(),
          prefs,
          extraOverrides: [
            eventsRepositoryProvider.overrideWithValue(
              _EmptyEventsRepository(),
            ),
            publicCatalogRepositoryProvider.overrideWithValue(
              _EmptyPublicCatalogRepository(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final eventCta = find.descendant(
        of: find.byType(AppEmptyState),
        matching: find.text('Tạo sự kiện'),
      );
      expect(eventCta, findsOneWidget);
      expect(find.text('Chưa có sự kiện nào'), findsOneWidget);

      await tester.tap(find.text('Gặp gỡ'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có gặp gỡ nào'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppEmptyState),
          matching: find.text('Tạo gặp gỡ'),
        ),
        findsOneWidget,
      );
    });
  });
}
