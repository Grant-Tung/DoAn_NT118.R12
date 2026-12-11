import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../../booking/application/booking_provider.dart';
import '../../booking/data/booking_models.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/settlement_provider.dart';
import '../data/settlement_models.dart';
import '../data/settlement_repository.dart';

/// Quyết toán của tôi gộp qua MỌI trip.
///
/// `GET /v1/api/wallet` chỉ trả nợ đã lưu thành `SettlementRecord`
/// (chỉ có sau khi ai đó bấm "Quyết toán" trong 1 trip) nên ví tổng
/// báo "không có khoản nợ" dù thành viên vẫn đang nợ trong trip
/// đã kiểm chứng bằng response thật: `/wallet` trả `debts: []` trong
/// khi `GET /settlements?tripId=<Huế>` trả 11 khoản, gồm tung nợ
/// kimdidau 664.348đ. Vì vậy ví tự tổng hợp: với mỗi trip của tôi,
/// gọi `GET /settlements?tripId=` (tính live, không lưu DB) rồi gộp
/// lại, khử trùng theo (người nợ, người được trả, số tiền).
/// Trả về rỗng khi chưa có trip / lỗi mạng — màn hình fallback về
/// `WalletSummary.settlements` như trước.
/// Gộp quyết toán từng trip thành 1 danh sách duy nhất: khử trùng theo
/// (người nợ, người được trả, số tiền) — cùng 1 khoản có thể xuất hiện
/// ở nhiều trip (mock bỏ qua tripId) hoặc vừa trong `/wallet` vừa
/// trong `/settlements?tripId=`. Giữ lại `tripTitle` của lần gặp đầu.
/// Hàm thuần để test được (xem `test/remote_data_parsing_test.dart`).
List<SettlementItem> mergeSettlementItems(
  List<(List<SettlementDebt> debts, String tripTitle)> perTrip,
  Map<String, String> names,
) {
  final seen = <String>{};
  final out = <SettlementItem>[];
  for (final (debts, tripTitle) in perTrip) {
    for (final d in debts) {
      if (d.amountVnd <= 0) continue;
      if (!seen.add('${d.fromUserId}|${d.toUserId}|${d.amountVnd}')) {
        continue;
      }
      out.add(
        SettlementItem(
          from: names[d.fromUserId] ?? d.fromUserId,
          to: names[d.toUserId] ?? d.toUserId,
          amountVnd: d.amountVnd,
          tripTitle: tripTitle,
        ),
      );
    }
  }
  return out;
}

final _walletAllSettlementsProvider = FutureProvider<List<SettlementItem>>((
  ref,
) async {
  final trips = ref.watch(tripListProvider);
  if (trips.isEmpty) return const [];
  final repo = ref.read(settlementRepositoryProvider);
  final names = await repo.loadUserNames();
  final perTrip = <(List<SettlementDebt>, String)>[];
  for (final trip in trips) {
    try {
      perTrip.add((await repo.getSettlements(trip.id), trip.title));
    } catch (_) {
      continue;
    }
  }
  return mergeSettlementItems(perTrip, names);
});

/// Một nhóm trong biểu đồ phân bổ chi tiêu chuyến.
class WalletCategoryTotal {
  const WalletCategoryTotal(this.label, this.amountVnd, this.color);

  final String label;
  final int amountVnd;
  final Color color;
}

/// Sáu nhóm chi phí cố định của biểu đồ, đúng thứ tự hiển thị.
const List<(String, Color)> kWalletExpenseGroups = [
  ('Ăn uống', AppColors.catFood),
  ('Di chuyển', AppColors.catTransport),
  ('Lưu trú', AppColors.catStay),
  ('Vé & hoạt động', AppColors.catActivity),
  ('Mua sắm', AppColors.catShopping),
  ('Khác', AppColors.catOther),
];

/// Gộp chi tiêu của một chuyến theo 6 nhóm biểu đồ. Category gốc
/// 'Hoạt động' (xem `TripExpense`) vào nhóm 'Vé & hoạt động', category
/// lạ vào 'Khác'. Hàm thuần để test được.
List<WalletCategoryTotal> walletExpenseBreakdown(List<TripExpense> expenses) {
  final totals = <String, int>{for (final g in kWalletExpenseGroups) g.$1: 0};
  for (final e in expenses) {
    final group = switch (e.category) {
      'Ăn uống' ||
      'Di chuyển' ||
      'Lưu trú' ||
      'Mua sắm' ||
      'Khác' => e.category,
      'Hoạt động' || 'Vé & hoạt động' => 'Vé & hoạt động',
      _ => 'Khác',
    };
    totals[group] = totals[group]! + e.amountVnd;
  }
  return [
    for (final g in kWalletExpenseGroups)
      WalletCategoryTotal(g.$1, totals[g.$1]!, g.$2),
  ];
}

/// Phân bổ mẫu khi chưa tải được chuyến nào: đúng số liệu seed chuyến
/// Huế 3N2D 2026 (tổng 9.868.104đ) trong `trip_repository.dart`.
const List<WalletCategoryTotal> kWalletSampleBreakdown = [
  WalletCategoryTotal('Ăn uống', 2680000, AppColors.catFood),
  WalletCategoryTotal('Di chuyển', 158000, AppColors.catTransport),
  WalletCategoryTotal('Lưu trú', 0, AppColors.catStay),
  WalletCategoryTotal('Vé & hoạt động', 2900000, AppColors.catActivity),
  WalletCategoryTotal('Mua sắm', 0, AppColors.catShopping),
  WalletCategoryTotal('Khác', 4130104, AppColors.catOther),
];

/// Một dòng lịch sử giao dịch của Ví.
class WalletTransaction {
  const WalletTransaction({
    required this.title,
    required this.subtitle,
    required this.date,
    required this.amountLabel,
    required this.isCredit,
    required this.icon,
    required this.color,
  });

  final String title;
  final String subtitle;
  final DateTime date;

  /// Số tiền đã định dạng kèm dấu, vd '+822.342đ', '−2.400.000đ',
  /// '+200 ★' cho giao dịch sao.
  final String amountLabel;
  final bool isCredit;
  final IconData icon;
  final Color color;
}

String _signedVnd(int amountVnd, {required bool credit}) =>
    '${credit ? '+' : '−'}${formatDotCount(amountVnd)}đ';

DateTime? _parseExpenseDate(String label) {
  final parts = label.split('/');
  if (parts.length != 3) return null;
  final d = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final y = int.tryParse(parts[2]);
  if (d == null || m == null || y == null) return null;
  return DateTime(y, m, d);
}

/// Giao dịch mẫu (nạp sao, hoàn tiền, nhận quyết toán, đặt vé...) —
/// phần ví chưa có nguồn local thật. Ngày cố định quanh chuyến Huế
/// mẫu 11/2026 để thứ tự lịch sử ổn định khi demo.
List<WalletTransaction> _sampleTransactions() => [
  WalletTransaction(
    title: 'Hoàn tiền vé Bà Nà Hills',
    subtitle: 'Đổi lịch tham quan · hoàn về ví',
    date: DateTime(2026, 12, 10),
    amountLabel: _signedVnd(450000, credit: true),
    isCredit: true,
    icon: LucideIcons.undo_2,
    color: AppColors.success,
  ),
  WalletTransaction(
    title: 'Nạp sao — gói 200 sao',
    subtitle: 'Thanh toán qua ví điện tử',
    date: DateTime(2026, 12, 8),
    amountLabel: '+200 ★',
    isCredit: true,
    icon: LucideIcons.star,
    color: AppColors.starAmber,
  ),
  WalletTransaction(
    title: 'Nhận quyết toán từ Minh Anh',
    subtitle: 'Huế 3N2D 2026 · phần chia 12 người',
    date: DateTime(2026, 12, 5),
    amountLabel: _signedVnd(822342, credit: true),
    isCredit: true,
    icon: LucideIcons.arrow_down_left,
    color: AppColors.success,
  ),
  WalletTransaction(
    title: 'Đặt phòng Meliá Vinpearl Hue',
    subtitle: '2 đêm · phòng đôi hướng sông',
    date: DateTime(2026, 12, 2),
    amountLabel: _signedVnd(2400000, credit: false),
    isCredit: false,
    icon: LucideIcons.bed_double,
    color: AppColors.catStay,
  ),
  WalletTransaction(
    title: 'Vé máy bay Hà Nội → Đà Nẵng',
    subtitle: 'VietJet Air · 1 hành khách',
    date: DateTime(2026, 11, 28),
    amountLabel: _signedVnd(1290000, credit: false),
    isCredit: false,
    icon: LucideIcons.plane,
    color: AppColors.catTransport,
  ),
  WalletTransaction(
    title: 'Thưởng sao check-in Đại Nội Huế',
    subtitle: 'Hoàn thành nhiệm vụ khám phá',
    date: DateTime(2026, 11, 20),
    amountLabel: '+50 ★',
    isCredit: true,
    icon: LucideIcons.map_pin_check,
    color: AppColors.starAmber,
  ),
  WalletTransaction(
    title: 'Hoàn tiền cọc thuê xe',
    subtitle: 'Huế 3N2D 2026 · trả xe đúng hẹn',
    date: DateTime(2026, 11, 16),
    amountLabel: _signedVnd(500000, credit: true),
    isCredit: true,
    icon: LucideIcons.undo_2,
    color: AppColors.success,
  ),
  WalletTransaction(
    title: 'Nạp AI Credits',
    subtitle: 'Gói dùng thử cho Grunt AI',
    date: DateTime(2026, 11, 12),
    amountLabel: '+100 ✨',
    isCredit: true,
    icon: LucideIcons.sparkles,
    color: AppColors.catActivity,
  ),
];

/// Lịch sử giao dịch đầy đủ: giao dịch mẫu + đơn đặt thật từ
/// `tp_v1_bookings` + chi tiêu chuyến local (`tp_v1_trips`), mới
/// nhất trước. Hàm thuần để test được.
List<WalletTransaction> buildWalletTransactions({
  required List<BookingRecord> bookings,
  required List<Trip> trips,
}) {
  final out = <WalletTransaction>[..._sampleTransactions()];
  for (final b in bookings) {
    out.add(
      WalletTransaction(
        title: b.title.isEmpty ? 'Đơn đặt ${b.kindLabel}' : b.title,
        subtitle:
            '${b.kindLabel}${b.code.isEmpty ? '' : ' · ${b.code}'} · ${b.status}',
        date: b.createdAt,
        amountLabel: _signedVnd(b.totalVnd, credit: false),
        isCredit: false,
        icon: switch (b.kind) {
          BookingKind.hotel => LucideIcons.bed_double,
          BookingKind.tour => LucideIcons.ticket,
          BookingKind.event => LucideIcons.ticket,
          BookingKind.order => LucideIcons.shopping_bag,
        },
        color: switch (b.kind) {
          BookingKind.hotel => AppColors.catStay,
          BookingKind.tour || BookingKind.event => AppColors.catActivity,
          BookingKind.order => AppColors.catShopping,
        },
      ),
    );
  }
  for (final trip in trips) {
    for (final e in trip.expenses) {
      out.add(
        WalletTransaction(
          title: e.title,
          subtitle:
              '${trip.title} · ${e.paidBy} đã trả'
              '${e.splitWith.length > 1 ? ' · chia ${e.splitWith.length} người' : ''}',
          date:
              _parseExpenseDate(e.dateLabel) ??
              trip.startDate ??
              DateTime(2026),
          amountLabel: _signedVnd(e.amountVnd, credit: false),
          isCredit: false,
          icon: switch (e.category) {
            'Ăn uống' => LucideIcons.utensils,
            'Di chuyển' => LucideIcons.car,
            'Lưu trú' => LucideIcons.bed_double,
            'Hoạt động' || 'Vé & hoạt động' => LucideIcons.ticket,
            'Mua sắm' => LucideIcons.shopping_bag,
            _ => LucideIcons.receipt,
          },
          color: switch (e.category) {
            'Ăn uống' => AppColors.catFood,
            'Di chuyển' => AppColors.catTransport,
            'Lưu trú' => AppColors.catStay,
            'Hoạt động' || 'Vé & hoạt động' => AppColors.catActivity,
            'Mua sắm' => AppColors.catShopping,
            _ => AppColors.catOther,
          },
        ),
      );
    }
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out;
}

/// Ví, Sao, AI Credits & Quyết toán Splitwise.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final trips = ref.watch(tripListProvider);
    final walletAsync = ref.watch(walletProvider);
    // Quyết toán gộp qua mọi trip — xem provider ở đầu file.
    final allSettlementsAsync = ref.watch(_walletAllSettlementsProvider);
    final fallbackTotal = trips.fold<int>(0, (s, t) => s + t.totalExpenseVnd);

    return Scaffold(
      appBar: AppBar(title: const Text('Ví & Quyết toán')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(walletProvider);
          ref.invalidate(_walletAllSettlementsProvider);
          ref.invalidate(bookingsProvider);
        },
        child: ListView(
          // Dựng sẵn các mục dưới (biểu đồ, lịch sử, quyết toán) để
          // cuộn không nhảy layout khi dữ liệu từng mục tải xong.
          cacheExtent: 1500,
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: walletAsync.when(
                  // Ô giữa là số dư AI credits — đọc từ
                  // GET /me/ai-credits (xem RemoteTripRepository
                  // .getWallet) nên đặt tên đúng là 'AI Credits'
                  // thay vì chuỗi thô '(chưa rõ tên)'.
                  data: (w) => _WalletStatsRow(
                    stars: user?.stars ?? w.stars,
                    aiCredits: user?.aiCredits ?? w.aiCredits,
                    totalLabel: formatVndShort(w.totalExpenseVnd),
                  ),
                  loading: () => _WalletStatsRow(
                    stars: user?.stars ?? 0,
                    aiCredits: user?.aiCredits ?? 500,
                    totalLabel: formatVndShort(fallbackTotal),
                  ),
                  error: (_, _) => _WalletStatsRow(
                    stars: user?.stars ?? 0,
                    aiCredits: user?.aiCredits ?? 500,
                    totalLabel: formatVndShort(fallbackTotal),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Tổng chi quy đổi sang ngoại tệ (GET /wallet/converted)
            // tỷ giá là bảng mock cố định phía server, UI ghi rõ minh họa.
            const _ConvertedTotalCard(),
            const SizedBox(height: 16),
            _ExpenseChartCard(trips: trips),
            const SizedBox(height: 16),
            _TransactionHistoryCard(trips: trips),
            const SizedBox(height: 16),
            const Text(
              'Quyết toán nhóm',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            walletAsync.when(
              data: (w) {
                // Ưu tiên quyết toán gộp qua mọi trip; khi chưa tải
                // được (mất mạng / chưa có trip) thì dùng danh sách
                // nợ kèm trong /wallet như trước.
                final aggregated = allSettlementsAsync.asData?.value;
                final settlements =
                    (aggregated != null && aggregated.isNotEmpty)
                    ? aggregated
                    : w.settlements;
                if (settlements.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.check_circle,
                        color: AppColors.greenPin,
                      ),
                      title: Text('Không có khoản nợ nào cần quyết toán'),
                    ),
                  );
                }
                return Column(
                  children: settlements
                      .map(
                        (s) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(
                              LucideIcons.arrow_right_left,
                              color: AppColors.primary,
                            ),
                            title: Text('${s.from} → ${s.to}'),
                            subtitle: Text(s.tripTitle),
                            trailing: TextButton(
                              // Backend chưa có endpoint gửi nhắc nợ tới
                              // người khác: nút "Nhắc" sao chép tin nhắn
                              // để người dùng tự gửi qua chat.
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text:
                                        'Nhắc nợ: bạn còn nợ ${formatVndShort(s.amountVnd)} trong chuyến “${s.tripTitle}”. Quyết toán giúp mình nhé!',
                                  ),
                                );
                                showTopAppToast(
                                  context,
                                  'Đã sao chép tin nhắn nhắc nợ tới ${s.from}',
                                );
                              },
                              child: Text(
                                '${formatVndShort(s.amountVnd)} · Nhắc',
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              // lỗi tải quyết toán có nút thử lại (mẫu Feed).
              error: (e, _) => Card(
                child: ListTile(
                  title: const Text('Không tải được quyết toán.'),
                  trailing: TextButton(
                    onPressed: () {
                      ref.invalidate(walletProvider);
                      ref.invalidate(_walletAllSettlementsProvider);
                    },
                    child: const Text('Thử lại'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Nhắc nợ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            // Nhắc nợ thật từ GET /wallet/reminders.
            ref
                .watch(walletRemindersProvider)
                .when(
                  data: (reminders) {
                    if (reminders.isEmpty) {
                      return const Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.check_circle,
                            color: AppColors.greenPin,
                          ),
                          title: Text('Không có khoản nhắc nợ nào'),
                        ),
                      );
                    }
                    return Column(
                      children: reminders
                          .map(
                            (r) => Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(
                                  Icons.notifications_outlined,
                                  color: AppColors.primary,
                                ),
                                title: Text('${r.fromUserId} nợ ${r.toUserId}'),
                                subtitle: Text(
                                  '${formatDotCount(r.amountVnd)}đ',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(
                                            text:
                                                'Nhắc nợ: bạn còn nợ ${formatDotCount(r.amountVnd)}đ. Quyết toán giúp mình nhé!',
                                          ),
                                        );
                                        showTopAppToast(
                                          context,
                                          'Đã sao chép tin nhắn nhắc nợ',
                                        );
                                      },
                                      child: const Text('Nhắc'),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        final ok = await ref
                                            .read(settlementProvider.notifier)
                                            .confirmPaid(r.id);
                                        if (ok) {
                                          ref.invalidate(
                                            walletRemindersProvider,
                                          );
                                        }
                                        if (context.mounted) {
                                          showTopAppToast(
                                            context,
                                            ok
                                                ? 'Đã xác nhận đã trả'
                                                : 'Xác nhận thất bại',
                                          );
                                        }
                                      },
                                      child: const Text('Đã trả'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Card(
                    child: ListTile(title: Text('Không tải được nhắc nợ: $e')),
                  ),
                ),
            const SizedBox(height: 16),
            Card(
              color: AppColors.onboardingLightBlue,
              child: ListTile(
                leading: const Icon(
                  LucideIcons.crown,
                  color: Color(0xFFF59E0B),
                ),
                title: const Text(
                  'Nâng cấp TravelPlanner PRO',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkBackground,
                  ),
                ),
                subtitle: const Text(
                  'Video kỷ niệm, chọn địa điểm check-in, thêm AI credits',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                trailing: FilledButton(
                  onPressed: () => showTopAppToast(
                    context,
                    'Chờ cấu hình SKU In-App Purchase',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accentPink,
                  ),
                  child: const Text('PRO'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hàng Sao / AI Credits / Tổng chi: mỗi ô một phần bằng nhau, chữ
/// tự thu nhỏ ở màn hẹp thay vì tràn ngang.
class _WalletStatsRow extends StatelessWidget {
  const _WalletStatsRow({
    required this.stars,
    required this.aiCredits,
    required this.totalLabel,
  });

  final int stars;
  final int aiCredits;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _WalletStat('Sao', '$stars ★')),
        Expanded(child: _WalletStat('AI Credits', '✨ $aiCredits')),
        Expanded(child: _WalletStat('Tổng chi', totalLabel)),
      ],
    );
  }
}

class _WalletStat extends StatelessWidget {
  const _WalletStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thẻ tổng chi quy đổi sang ngoại tệ (`GET /wallet/converted`).
///
/// Tỷ giá là bảng MOCK cố định phía server — thẻ ghi rõ "tỷ giá minh
/// họa" để user không tưởng là tỷ giá thật.
class _ConvertedTotalCard extends ConsumerStatefulWidget {
  const _ConvertedTotalCard();

  @override
  ConsumerState<_ConvertedTotalCard> createState() =>
      _ConvertedTotalCardState();
}

class _ConvertedTotalCardState extends ConsumerState<_ConvertedTotalCard> {
  String _currency = 'USD';
  late Future<WalletConverted> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<WalletConverted> _load() =>
      ref.read(settlementRepositoryProvider).getWalletConverted(_currency);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tổng chi quy đổi',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBg(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: DropdownButton<String>(
                    value: _currency,
                    underline: const SizedBox.shrink(),
                    items: kConvertibleCurrencies
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (c) {
                      if (c == null) return;
                      setState(() {
                        _currency = c;
                        _future = _load();
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FutureBuilder<WalletConverted>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return Text(
                    'Đang quy đổi...',
                    style: TextStyle(color: AppColors.textSecondary(context)),
                  );
                }
                if (snap.hasError || !snap.hasData) {
                  return Text(
                    'Không quy đổi được lúc này.',
                    style: TextStyle(color: AppColors.textSecondary(context)),
                  );
                }
                final converted = snap.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      converted.display,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${converted.rateLabel} · Tỷ giá minh họa (server '
                      'dùng bảng cố định, không phải tỷ giá thật).',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Màu số tiền vào/ra đạt tương phản ở cả sáng và tối.
Color _creditColor(BuildContext context) =>
    AppColors.isDark(context) ? const Color(0xFF4ADE80) : AppColors.success;

Color _debitColor(BuildContext context) =>
    AppColors.isDark(context) ? const Color(0xFFF87171) : AppColors.error;

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

/// Biểu đồ thanh ngang phân bổ chi tiêu theo nhóm của một chuyến.
///
/// Nguồn số: chi tiêu thật của chuyến Huế mẫu (ưu tiên) hoặc chuyến
/// chi nhiều nhất trong `tp_v1_trips`; chưa tải được chuyến thì dùng
/// phân bổ mẫu khớp tổng Huế 9.868.104đ. Vẽ bằng widget thuần.
class _ExpenseChartCard extends StatelessWidget {
  const _ExpenseChartCard({required this.trips});

  final List<Trip> trips;

  @override
  Widget build(BuildContext context) {
    Trip? trip;
    for (final t in trips) {
      if (t.id == 'trip_hue_2026' && t.expenses.isNotEmpty) {
        trip = t;
        break;
      }
      if (t.expenses.isNotEmpty &&
          (trip == null || t.totalExpenseVnd > trip.totalExpenseVnd)) {
        trip = t;
      }
    }
    final breakdown = trip == null
        ? kWalletSampleBreakdown
        : walletExpenseBreakdown(trip.expenses);
    final total = breakdown.fold<int>(0, (s, g) => s + g.amountVnd);
    final maxAmount = breakdown.fold<int>(
      0,
      (m, g) => g.amountVnd > m ? g.amountVnd : m,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Phân bổ chi tiêu chuyến',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              '${trip?.title ?? 'Huế 3N2D 2026'} · Tổng '
              '${formatDotCount(total)}đ',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 14),
            for (final group in breakdown) ...[
              _CategoryBarRow(
                group: group,
                fraction: maxAmount == 0 ? 0 : group.amountVnd / maxAmount,
                percent: total == 0 ? 0 : group.amountVnd / total * 100,
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  const _CategoryBarRow({
    required this.group,
    required this.fraction,
    required this.percent,
  });

  final WalletCategoryTotal group;

  /// Độ dài thanh so với nhóm chi nhiều nhất (0..1).
  final double fraction;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final percentLabel = '${percent.toStringAsFixed(1).replaceAll('.', ',')}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: group.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                group.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${formatDotCount(group.amountVnd)}đ',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              child: Text(
                percentLabel,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary(context),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Stack(
            children: [
              Container(height: 10, color: AppColors.border(context)),
              FractionallySizedBox(
                widthFactor: fraction.clamp(0, 1),
                child: Container(height: 10, color: group.color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lịch sử giao dịch: mẫu + đơn đặt thật (`tp_v1_bookings`) + chi
/// tiêu chuyến local. Mặc định hiện 8 dòng, bấm xem tất cả để mở hết.
class _TransactionHistoryCard extends ConsumerStatefulWidget {
  const _TransactionHistoryCard({required this.trips});

  final List<Trip> trips;

  @override
  ConsumerState<_TransactionHistoryCard> createState() =>
      _TransactionHistoryCardState();
}

class _TransactionHistoryCardState
    extends ConsumerState<_TransactionHistoryCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    // Đơn đặt lỗi/chưa tải xong thì lịch sử vẫn hiện mẫu + chi tiêu
    // chuyến, không chặn cả thẻ.
    final bookings = ref.watch(bookingsProvider).asData?.value ?? const [];
    final transactions = buildWalletTransactions(
      bookings: bookings,
      trips: widget.trips,
    );
    final visible = _expanded ? transactions : transactions.take(8).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lịch sử giao dịch',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Nạp sao, chi tiêu chuyến, đặt chỗ và hoàn tiền',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < visible.length; i++) ...[
              _TransactionRow(transaction: visible[i]),
              if (i < visible.length - 1)
                Divider(height: 1, color: AppColors.border(context)),
            ],
            if (transactions.length > 8)
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded
                        ? 'Thu gọn'
                        : 'Xem tất cả ${transactions.length} giao dịch',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction});

  final WalletTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: transaction.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(transaction.icon, size: 20, color: transaction.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatDate(transaction.date)} · '
                  '${transaction.subtitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            transaction.amountLabel,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: transaction.isCredit
                  ? _creditColor(context)
                  : _debitColor(context),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
