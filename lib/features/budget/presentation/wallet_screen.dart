import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/settlement_provider.dart';
import '../data/settlement_models.dart';
import '../data/settlement_repository.dart';

/// Quyết toán của tôi gộp qua MỌI trip (§6.2-10b).
///
/// `GET /v1/api/wallet` chỉ trả nợ đã lưu thành `SettlementRecord`
/// (chỉ có sau khi ai đó bấm "Quyết toán" trong 1 trip) nên ví tổng
/// báo "không có khoản nợ" dù thành viên vẫn đang nợ trong trip —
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
/// Hàm thuần để test được (xem `test/group_a_fixes_test.dart`).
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

/// Ví, Sao, AI Credits & Quyết toán Splitwise (mục 4.5 & 4.11 đặc tả).
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final trips = ref.watch(tripListProvider);
    final walletAsync = ref.watch(walletProvider);
    // Quyết toán gộp qua mọi trip (§6.2-10b) — xem provider ở đầu file.
    final allSettlementsAsync = ref.watch(_walletAllSettlementsProvider);
    final fallbackTotal = trips.fold<int>(0, (s, t) => s + t.totalExpenseVnd);

    return Scaffold(
      appBar: AppBar(title: const Text('Ví & Quyết toán')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(walletProvider);
          ref.invalidate(_walletAllSettlementsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: walletAsync.when(
                  data: (w) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _WalletStat('Sao', '${user?.stars ?? w.stars} ★'),
                      // §6.2-10a: ô giữa là số dư AI credits — đọc từ
                      // GET /me/ai-credits (xem RemoteTripRepository
                      // .getWallet) nên đặt tên đúng là 'AI Credits'
                      // thay vì chuỗi thô '(chưa rõ tên)'.
                      _WalletStat(
                        'AI Credits',
                        '✨ ${user?.aiCredits ?? w.aiCredits}',
                      ),
                      _WalletStat(
                        'Tổng chi',
                        formatVndShort(w.totalExpenseVnd),
                      ),
                    ],
                  ),
                  loading: () => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _WalletStat('Sao', '${user?.stars ?? 0} ★'),
                      _WalletStat('AI Credits', '✨ ${user?.aiCredits ?? 500}'),
                      _WalletStat('Tổng chi', formatVndShort(fallbackTotal)),
                    ],
                  ),
                  error: (_, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _WalletStat('Sao', '${user?.stars ?? 0} ★'),
                      _WalletStat('AI Credits', '✨ ${user?.aiCredits ?? 500}'),
                      _WalletStat('Tổng chi', formatVndShort(fallbackTotal)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Tổng chi quy đổi sang ngoại tệ (GET /wallet/converted) —
            // tỷ giá là bảng mock cố định phía server, UI ghi rõ minh họa.
            const _ConvertedTotalCard(),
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
                              // để người dùng tự gửi qua chat (P1-8).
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
              // Hướng 3: lỗi tải quyết toán có nút thử lại (mẫu Feed).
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
            // Nhắc nợ thật từ GET /wallet/reminders (P1-8).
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
                  'Nâng cấp OnDetour PRO',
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

class _WalletStat extends StatelessWidget {
  const _WalletStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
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

  Future<WalletConverted> _load() => ref
      .read(settlementRepositoryProvider)
      .getWalletConverted(_currency);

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
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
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
                        .map(
                          (c) =>
                              DropdownMenuItem(value: c, child: Text(c)),
                        )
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
                    style: TextStyle(
                      color: AppColors.textSecondary(context),
                    ),
                  );
                }
                if (snap.hasError || !snap.hasData) {
                  return Text(
                    'Không quy đổi được lúc này.',
                    style: TextStyle(
                      color: AppColors.textSecondary(context),
                    ),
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
