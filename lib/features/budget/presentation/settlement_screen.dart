import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../application/settlement_provider.dart';
import '../data/settlement_models.dart';

/// Màn Quyết toán đầy đủ của 1 trip (P1-8):
/// sổ cái theo danh mục, cảnh báo vượt ngân sách, nợ đã tối giản,
/// nhắc nợ, xác nhận đã trả.
class SettlementScreen extends ConsumerStatefulWidget {
  const SettlementScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends ConsumerState<SettlementScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(settlementProvider.notifier).load(widget.tripId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(settlementProvider);
    final trips = ref.watch(tripListProvider);
    final trip = trips.cast<Trip?>().firstWhere(
      (t) => t?.id == widget.tripId,
      orElse: () => null,
    );

    return Scaffold(
      appBar: AppBar(title: Text('Quyết toán — ${trip?.title ?? 'Chuyến đi'}')),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(settlementProvider.notifier).load(widget.tripId),
        child: state.isLoading && state.budget == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (state.error != null)
                    Card(
                      color: AppColors.onboardingLightBlue,
                      child: ListTile(
                        leading: const Icon(Icons.error_outline),
                        title: Text(state.error!),
                      ),
                    ),
                  _buildBudgetCard(context, state, trip),
                  const SizedBox(height: 16),
                  _buildDebtsCard(context, state),
                  const SizedBox(height: 16),
                  _buildRemindersCard(context, state, trip),
                ],
              ),
      ),
    );
  }

  Widget _buildBudgetCard(
    BuildContext context,
    SettlementState state,
    Trip? trip,
  ) {
    final budget = state.budget ?? BudgetOverview.empty();
    final limit = trip?.budgetLimitVnd ?? 0;
    final total = budget.totalVnd;
    final ratio = limit > 0 ? total / limit : 0.0;
    final over = limit > 0 && total > limit;
    final warning = limit > 0 && !over && ratio >= 0.8;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ngân sách chuyến đi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _BudgetStat('Đã chi', '${formatDotCount(total)}đ'),
                _BudgetStat(
                  'Mỗi người',
                  '${formatDotCount(budget.perPersonVnd)}đ',
                ),
                _BudgetStat(
                  'Hạn mức',
                  limit > 0 ? '${formatDotCount(limit)}đ' : 'Chưa đặt',
                ),
              ],
            ),
            if (limit > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                backgroundColor: AppColors.border(context),
                color: over
                    ? AppColors.dangerRed
                    : warning
                    ? const Color(0xFFF59E0B)
                    : AppColors.greenPin,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 8),
              if (over)
                _AlertRow(
                  'Đã vượt ngân sách ${(100 * (total - limit) / limit).round()}% — xem lại các khoản chi bên dưới.',
                  isDanger: true,
                )
              else if (warning)
                const _AlertRow(
                  'Đã dùng trên 80% ngân sách — sắp chạm hạn mức.',
                  isDanger: false,
                ),
            ],
            if (budget.byCategory.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Theo danh mục',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ...budget.byCategory.entries.map((e) {
                final share = total > 0 ? e.value / total : 0.0;
                // Ngưỡng tự quyết: 1 danh mục chiếm từ 50% tổng chi trở
                // lên thì gắn cờ "chiếm phần lớn" (đặc tả không có hạn
                // mức riêng từng danh mục).
                final dominant = share >= 0.5;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.key)),
                      if (dominant)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.flag_outlined,
                            size: 16,
                            color: Color(0xFFF59E0B),
                          ),
                        ),
                      Text(
                        '${formatDotCount(e.value)}đ · ${(share * 100).round()}%',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDebtsCard(BuildContext context, SettlementState state) {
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
                    'Nợ đã tối giản',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final ok = await ref
                        .read(settlementProvider.notifier)
                        .confirmSettlements();
                    if (!context.mounted) return;
                    showTopAppToast(
                      context,
                      ok
                          ? 'Đã lưu quyết toán'
                          : 'Lưu quyết toán thất bại',
                    );
                  },
                  child: const Text('Tính lại & lưu'),
                ),
              ],
            ),
            const Text(
              'Thuật toán tham lam tối thiểu giao dịch: người nợ nhiều '
              'nhất trả cho người được nhận nhiều nhất, tới khi hết nợ.',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 8),
            if (state.debts.isEmpty)
              const ListTile(
                leading: Icon(
                  Icons.check_circle,
                  color: AppColors.greenPin,
                ),
                title: Text('Không có khoản nợ nào cần quyết toán'),
              )
            else
              ...state.debts.map(
                (d) => _DebtRow(
                  debt: d,
                  fromName: state.displayName(d.fromUserId),
                  toName: state.displayName(d.toUserId),
                ),
              ),
            if (state.records.isNotEmpty) ...[
              const Divider(),
              const Text(
                'Đã lưu',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              ...state.records.map(
                (r) => ListTile(
                  dense: true,
                  title: Text(
                    '${state.displayName(r.fromUserId)} → ${state.displayName(r.toUserId)}',
                  ),
                  trailing: r.isPaid
                      ? const Chip(label: Text('Đã trả'))
                      : TextButton(
                          onPressed: () async {
                            final ok = await ref
                                .read(settlementProvider.notifier)
                                .confirmPaid(r.id);
                            if (!context.mounted) return;
                            showTopAppToast(
                              context,
                              ok ? 'Đã xác nhận đã trả' : 'Xác nhận thất bại',
                            );
                          },
                          child: const Text('Đã trả'),
                        ),
                  subtitle: Text('${formatDotCount(r.amountVnd)}đ'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRemindersCard(
    BuildContext context,
    SettlementState state,
    Trip? trip,
  ) {
    final mine = state.reminders
        .where((r) => r.tripId == widget.tripId)
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhắc nợ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Backend chưa có endpoint gửi nhắc nợ tới người khác, nên '
              'nút “Nhắc” sẽ sao chép tin nhắn để bạn tự gửi qua chat.',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 8),
            if (mine.isEmpty)
              const ListTile(
                leading: Icon(
                  Icons.check_circle,
                  color: AppColors.greenPin,
                ),
                title: Text('Không có khoản nhắc nợ nào'),
              )
            else
              ...mine.map(
                (r) => ListTile(
                  title: Text(
                    '${state.displayName(r.fromUserId)} nợ ${state.displayName(r.toUserId)}',
                  ),
                  subtitle: Text('${formatDotCount(r.amountVnd)}đ'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () {
                          final msg =
                              'Nhắc nợ: bạn còn nợ ${state.displayName(r.toUserId)} '
                              '${formatDotCount(r.amountVnd)}đ trong chuyến '
                              '“${trip?.title ?? 'du lịch'}”. Quyết toán giúp mình nhé!';
                          Clipboard.setData(ClipboardData(text: msg));
                          showTopAppToast(
                            context,
                            'Đã sao chép tin nhắn nhắc nợ — gửi qua chat nhé',
                          );
                        },
                        child: const Text('Nhắc'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await ref
                              .read(settlementProvider.notifier)
                              .confirmPaid(r.id);
                          if (!context.mounted) return;
                          showTopAppToast(
                            context,
                            ok ? 'Đã xác nhận đã trả' : 'Xác nhận thất bại',
                          );
                        },
                        child: const Text('Đã trả'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BudgetStat extends StatelessWidget {
  const _BudgetStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow(this.text, {required this.isDanger});

  final String text;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.warning_amber_rounded,
          size: 18,
          color: isDanger ? AppColors.dangerRed : const Color(0xFFF59E0B),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDanger ? AppColors.dangerRed : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DebtRow extends StatelessWidget {
  const _DebtRow({
    required this.debt,
    required this.fromName,
    required this.toName,
  });

  final SettlementDebt debt;
  final String fromName;
  final String toName;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.arrow_right_alt, color: AppColors.primary),
      title: Text('$fromName → $toName'),
      trailing: Text(
        '${formatDotCount(debt.amountVnd)}đ',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}
