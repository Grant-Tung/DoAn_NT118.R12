import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/storage/local_demo_store.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';

/// Task 3 — chuyến đi lưu local thật + xem chuyến công khai trên Feed.
///
/// - Tạo chuyến xong đọc lại từ SharedPreferences (instance repository
///   mới, như tắt/mở lại app) vẫn thấy chuyến + lịch trình theo ngày.
/// - Thêm chi tiêu 250.000đ thì tổng chi tăng đúng và còn nguyên sau
///   khi đọc lại, kể cả với chuyến mẫu Huế.
/// - Mọi thẻ chuyến trên Feed đều mở được chi tiết công khai đầy đủ.
/// - "Dùng lịch trình này" (clone) tăng số chuyến của tôi lên 1, id usr_.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('tạo chuyến Đà Lạt 3 ngày: lịch trình thật + lưu local', () async {
    final repo = MockTripRepository();
    final created = await repo.createTrip(
      title: 'Đà Lạt cuối tuần',
      destinations: ['Đà Lạt'],
      dayCount: 3,
      budgetLimitVnd: 6000000,
      startDate: DateTime(2026, 12, 25),
    );

    expect(created.id, startsWith('usr_'));
    expect(created.members.single.name, 'Công Tùng');
    // 4 hoạt động/ngày, đủ 3 ngày, tên điểm thật chứ không chung chung.
    expect(created.activities, hasLength(12));
    for (var day = 1; day <= 3; day++) {
      final dayActs = created.activities.where((a) => a.dayIndex == day);
      expect(dayActs, hasLength(4), reason: 'ngày $day phải đủ 4 hoạt động');
    }
    expect(
      created.activities.any((a) => a.title.startsWith('Khám phá')),
      isFalse,
    );
    expect(created.activities.every((a) => a.time.contains(':')), isTrue);
    expect(
      created.activities.where((a) => a.costVnd > 0).length,
      greaterThanOrEqualTo(8),
    );

    // Đã ghi vào SharedPreferences dưới key tp_v1_trips.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocalDemoStore.tripsKey), contains(created.id));

    // Instance mới (như mở lại app) vẫn thấy chuyến, đứng đầu danh sách.
    final reloaded = await MockTripRepository().getTrips();
    expect(reloaded.first.id, created.id);
    expect(reloaded.first.activities, hasLength(12));
  });

  test('thêm chi 250.000đ: tổng tăng đúng và còn sau khi đọc lại', () async {
    final repo = MockTripRepository();
    final created = await repo.createTrip(
      title: 'Hà Nội ăn sập phố cổ',
      destinations: ['Hà Nội'],
      dayCount: 2,
      budgetLimitVnd: 4000000,
    );
    expect(created.totalExpenseVnd, 0);

    await repo.addExpense(
      created.id,
      const TripExpense(
        id: 'exp_test_1',
        title: 'Bún chả Hương Liên',
        category: 'Ăn uống',
        amountVnd: 250000,
        paidBy: 'Công Tùng',
        dateLabel: 'Hôm nay',
        splitWith: ['Công Tùng'],
      ),
    );

    final reloaded = await MockTripRepository().getTrips();
    final mine = reloaded.firstWhere((t) => t.id == created.id);
    expect(mine.totalExpenseVnd, 250000);
    expect(mine.expenses.single.title, 'Bún chả Hương Liên');
  });

  test('Huế mẫu: 12 người, tổng 9.868.104đ, 822.342đ/người', () async {
    final hue = await MockTripRepository().getPublicTrip('trip_hue_2026');
    expect(hue, isNotNull);
    expect(hue!.members, hasLength(12));
    expect(hue.totalExpenseVnd, 9868104);
    expect(hue.perPersonVnd, 822342);
    expect(formatVndTrieu(hue.totalExpenseVnd), '9,87 triệu');

    // Thêm chi vào chuyến mẫu cũng lưu local, tổng tự cộng động.
    await MockTripRepository().addExpense(
      'trip_hue_2026',
      const TripExpense(
        id: 'exp_test_hue',
        title: 'Chè Hẻm',
        category: 'Ăn uống',
        amountVnd: 250000,
        paidBy: 'Công Tùng',
        dateLabel: 'Hôm nay',
        splitWith: ['Công Tùng'],
      ),
    );
    final after = await MockTripRepository().getPublicTrip('trip_hue_2026');
    expect(after!.totalExpenseVnd, 9868104 + 250000);
  });

  test('mọi thẻ chuyến trên Feed đều có chi tiết công khai đầy đủ', () async {
    final posts = await MockFeedRepository().getForYouPosts();
    final tripPosts = posts.where((p) => p.isTripShare).toList();
    expect(tripPosts.length, greaterThanOrEqualTo(4));

    final repo = MockTripRepository();
    for (final post in tripPosts) {
      expect(post.tripId, isNotNull, reason: '${post.id} thiếu tripId');
      final trip = await repo.getPublicTrip(post.tripId!);
      expect(trip, isNotNull, reason: '${post.id} -> ${post.tripId} trắng');
      expect(trip!.activities, isNotEmpty, reason: post.tripId);
      expect(trip.expenses, isNotEmpty, reason: post.tripId);
      expect(trip.members, isNotEmpty, reason: post.tripId);
      expect(trip.totalExpenseVnd, greaterThan(0), reason: post.tripId);
      // Đủ hoạt động cho từng ngày của chuyến.
      for (var day = 1; day <= trip.dayCount; day++) {
        expect(
          trip.activities.any((a) => a.dayIndex == day),
          isTrue,
          reason: '${post.tripId} thiếu lịch trình ngày $day',
        );
      }
    }
  });

  test('clone Đà Lạt: chuyến của tôi tăng 1, id usr_, lưu local', () async {
    final repo = MockTripRepository();
    final before = (await repo.getTrips()).length;

    final clone = await repo.cloneTrip('trip_dalat_2026');
    expect(clone.id, startsWith('usr_'));
    expect(clone.title, 'Bản sao của Đà Lạt 2N1Đ săn mây');
    expect(clone.activities, isNotEmpty);
    expect(clone.members.single.name, 'Công Tùng');

    final after = await MockTripRepository().getTrips();
    expect(after.length, before + 1);
    expect(after.any((t) => t.id == clone.id), isTrue);
    // Chuyến công khai gốc không lọt vào danh sách của tôi.
    expect(after.any((t) => t.id == 'trip_dalat_2026'), isFalse);
  });

  test('xóa chuyến mẫu thì mở lại app không hiện lại', () async {
    final repo = MockTripRepository();
    await repo.deleteTrip('trip_sapa_2026');
    final reloaded = await MockTripRepository().getTrips();
    expect(reloaded.any((t) => t.id == 'trip_sapa_2026'), isFalse);
    expect(
      await MockTripRepository().getPublicTrip('trip_sapa_2026'),
      isNull,
    );
  });
}
