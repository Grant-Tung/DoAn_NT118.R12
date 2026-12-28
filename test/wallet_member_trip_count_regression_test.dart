import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/chat/data/trip_group_chat.dart';
import 'package:travelplanner/features/profile/presentation/profile_screen.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';

/// Hồi quy lệch số liệu giữa các màn:
/// - Ví: thẻ "Tổng chi" tính từ chính phân bổ biểu đồ — thêm chi
///   tiêu 120.000đ vào chuyến Huế (9.868.104đ) thì cả hai cùng lên
///   9.988.104đ, không còn thẻ tổng đứng yên ở số server cũ.
/// - Chat nhóm: số thành viên = đúng danh sách thành viên chuyến
///   (Huế 12), không tự cộng thêm mình thành 13.
/// - Hồ sơ: ô "Chuyến đi" = độ dài danh sách chuyến hiển thị (4),
///   không lấy max với số mẫu 6.

TripExpense _expense(String id, String category, int amountVnd) =>
    TripExpense(
      id: id,
      title: 'Chi $id',
      category: category,
      amountVnd: amountVnd,
      paidBy: 'Kim',
      dateLabel: '13/11/2026',
      splitWith: const ['Kim'],
    );

Trip _trip({
  required String id,
  List<TripExpense> expenses = const [],
  List<TripMember> members = const [],
}) => Trip(
  id: id,
  title: 'Huế 3N2D 2026',
  dateRangeLabel: '13.11 → 15.11.2026',
  destinations: const ['Huế'],
  dayCount: 3,
  budgetLimitVnd: 12000000,
  inviteCode: 'HUE2026',
  activities: const [],
  expenses: expenses,
  members: members,
  notes: const [],
  memoryLabels: const [],
);

/// Chi tiêu seed Huế: tổng 9.868.104đ.
List<TripExpense> _hueExpenses() => [
  _expense('e1', 'Ăn uống', 2680000),
  _expense('e2', 'Di chuyển', 158000),
  _expense('e3', 'Hoạt động', 2900000),
  _expense('e4', 'Khác', 4130104),
];

void main() {
  group('Ví: thẻ tổng cùng nguồn với phân bổ', () {
    test('chưa thêm chi: tổng phân bổ 9.868.104đ', () {
      final chart = walletChartData([
        _trip(id: 'trip_hue_2026', expenses: _hueExpenses()),
      ]);
      expect(chart.title, 'Huế 3N2D 2026');
      expect(walletBreakdownTotal(chart.breakdown), 9868104);
      expect(formatVndShort(walletBreakdownTotal(chart.breakdown)), '9,87 Tr đ');
    });

    test('thêm chi 120.000đ: phân bổ và thẻ tổng cùng lên 9.988.104đ', () {
      final chart = walletChartData([
        _trip(
          id: 'trip_hue_2026',
          expenses: [..._hueExpenses(), _expense('e5', 'Ăn uống', 120000)],
        ),
      ]);
      final total = walletBreakdownTotal(chart.breakdown);
      expect(total, 9988104);
      // Nhãn thẻ tổng suy ra từ chính total này nên không thể lệch.
      expect(formatVndShort(total), '9,99 Tr đ');
      expect(
        chart.breakdown.firstWhere((g) => g.label == 'Ăn uống').amountVnd,
        2800000,
      );
    });

    test('chưa tải được chuyến: phân bổ mẫu khớp thẻ tổng', () {
      final chart = walletChartData(const []);
      expect(walletBreakdownTotal(chart.breakdown), 9868104);
    });
  });

  group('Chat nhóm: thành viên đúng danh sách chuyến', () {
    test('12 thành viên chuyến -> header 12, không cộng thêm mình', () {
      final trip = _trip(
        id: 'trip_hue_2026',
        members: [
          const TripMember(id: 'm1', name: 'Kim (Chủ trip)', role: 'owner'),
          for (var i = 2; i <= 12; i++)
            TripMember(id: 'm$i', name: 'Bạn $i', role: 'member'),
        ],
      );
      final names = tripChatMemberNames(trip);
      expect(names, hasLength(trip.members.length));
      expect(names.first, 'Kim');
      expect(names, isNot(contains('Công Tùng')));
    });

    test('mình đã là thành viên thì không nhân đôi', () {
      final trip = _trip(
        id: 'trip_x',
        members: const [
          TripMember(id: 'm1', name: 'Công Tùng', role: 'owner'),
          TripMember(id: 'm2', name: 'Kim', role: 'member'),
        ],
      );
      expect(tripChatMemberNames(trip), ['Công Tùng', 'Kim']);
    });
  });

  group('Hồ sơ: ô Chuyến đi khớp danh sách', () {
    test('4 chuyến trong danh sách -> ô thống kê 4', () {
      final trips = [
        for (var i = 1; i <= 4; i++) _trip(id: 'trip_$i'),
      ];
      expect(profileTripCount(trips), trips.length);
      expect(profileTripCount(trips), 4);
      expect(profileTripCount(const []), 0);
    });
  });
}
