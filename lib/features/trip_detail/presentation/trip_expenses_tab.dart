import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../data/trip_models.dart';

/// Tab Chi tiêu trong chi tiết chuyến đi, bố cục theo bản tham chiếu:
/// "Đã chi" + thanh ngân sách, donut theo nhóm chi kèm chú thích,
/// "Công nợ nhóm" từng thành viên và nút "Ai trả ai" mở sheet quyết
/// toán tối giản. Mọi số liệu tính trực tiếp từ [Trip.expenses] thật.

/// Màu donut/chú thích theo nhóm chi, đồng bộ [AppColors].
Color expenseCategoryColor(String category) => switch (category) {
  'Ăn uống' => AppColors.catFood,
  'Di chuyển' => AppColors.catTransport,
  'Hoạt động' => AppColors.catActivity,
  'Lưu trú' => AppColors.primaryFilled,
  'Mua sắm' => AppColors.accentPink,
  _ => AppColors.catOther,
};

/// Tên nhóm chi theo locale (dữ liệu vẫn lưu tên tiếng Việt).
String expenseCategoryLabel(BuildContext context, String category) =>
    switch (category) {
      'Ăn uống' => AppStrings.of(context, 'catFood'),
      'Di chuyển' => AppStrings.of(context, 'catTransport'),
      'Hoạt động' => AppStrings.of(context, 'catActivity'),
      'Lưu trú' => AppStrings.of(context, 'catStay'),
      'Mua sắm' => AppStrings.of(context, 'catShopping'),
      _ => AppStrings.of(context, 'catOther'),
    };

const _knownCategories = [
  'Ăn uống',
  'Di chuyển',
  'Lưu trú',
  'Hoạt động',
  'Mua sắm',
  'Khác',
];

/// Tổng chi theo nhóm (nhóm lạ gộp vào "Khác"), lớn nhất trước,
/// chỉ giữ nhóm có chi thật.
List<MapEntry<String, int>> expenseCategoryTotals(Trip trip) {
  final byCat = <String, int>{};
  for (final e in trip.expenses) {
    final key = _knownCategories.contains(e.category) ? e.category : 'Khác';
    byCat[key] = (byCat[key] ?? 0) + e.amountVnd;
  }
  final entries = byCat.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return entries;
}

/// Cân đối của một thành viên: đã trả, phần chia và chênh lệch ròng
/// (dương = được nhận lại, âm = còn nợ, 0 = đã trả xong).
class MemberBalance {
  const MemberBalance({
    required this.name,
    required this.avatar,
    required this.paidVnd,
    required this.shareVnd,
  });

  final String name;
  final String avatar;
  final int paidVnd;
  final int shareVnd;

  int get netVnd => paidVnd - shareVnd;
}

/// Tên hiển thị thành viên có thể kèm hậu tố vai trò ("Kim (Chủ trip)")
/// trong khi khoản chi ghi tên ngắn ("Kim") — chuẩn hóa để khớp nhau.
String _normalizeName(String name) =>
    name.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();

/// Cân đối từng thành viên tính từ khoản chi thật: người trả cộng
/// [MemberBalance.paidVnd], mỗi khoản chia đều cho `splitWith`
/// (rỗng = chia cho toàn bộ thành viên).
List<MemberBalance> memberBalances(Trip trip) {
  final paid = <String, int>{};
  final share = <String, double>{};
  final memberNames = trip.members.map((m) => _normalizeName(m.name)).toList();

  for (final e in trip.expenses) {
    final payer = _normalizeName(e.paidBy);
    paid[payer] = (paid[payer] ?? 0) + e.amountVnd;
    final splitters = e.splitWith.isEmpty
        ? memberNames
        : e.splitWith.map(_normalizeName).toList();
    if (splitters.isEmpty) continue;
    final each = e.amountVnd / splitters.length;
    for (final name in splitters) {
      share[name] = (share[name] ?? 0) + each;
    }
  }

  final balances = <MemberBalance>[];
  final seen = <String>{};
  for (final member in trip.members) {
    final key = _normalizeName(member.name);
    seen.add(key);
    balances.add(
      MemberBalance(
        name: member.name,
        avatar: member.avatar,
        paidVnd: paid[key] ?? 0,
        shareVnd: (share[key] ?? 0).round(),
      ),
    );
  }
  // Người trả/chia không nằm trong danh sách thành viên vẫn hiện để
  // tổng cân đối không bị lệch.
  for (final name in {...paid.keys, ...share.keys}) {
    if (seen.contains(name)) continue;
    balances.add(
      MemberBalance(
        name: name,
        avatar: '',
        paidVnd: paid[name] ?? 0,
        shareVnd: (share[name] ?? 0).round(),
      ),
    );
  }
  return balances;
}

/// Một khoản chuyển tiền trong quyết toán tối giản.
class SimplifiedDebt {
  const SimplifiedDebt({
    required this.from,
    required this.to,
    required this.amountVnd,
  });

  final String from;
  final String to;
  final int amountVnd;
}

/// Thuật toán tham lam tối thiểu giao dịch: người nợ nhiều nhất trả
/// cho người được nhận nhiều nhất, tới khi hết nợ.
List<SimplifiedDebt> simplifiedDebts(List<MemberBalance> balances) {
  final debtors =
      balances
          .where((b) => b.netVnd < 0)
          .map((b) => (name: _normalizeName(b.name), amount: -b.netVnd))
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));
  final creditors =
      balances
          .where((b) => b.netVnd > 0)
          .map((b) => (name: _normalizeName(b.name), amount: b.netVnd))
          .toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

  final debts = <SimplifiedDebt>[];
  var i = 0;
  var j = 0;
  var debtLeft = debtors.isEmpty ? 0 : debtors.first.amount;
  var creditLeft = creditors.isEmpty ? 0 : creditors.first.amount;
  while (i < debtors.length && j < creditors.length) {
    final pay = math.min(debtLeft, creditLeft);
    if (pay > 0) {
      debts.add(
        SimplifiedDebt(
          from: debtors[i].name,
          to: creditors[j].name,
          amountVnd: pay,
        ),
      );
    }
    debtLeft -= pay;
    creditLeft -= pay;
    if (debtLeft == 0) {
      i++;
      if (i < debtors.length) debtLeft = debtors[i].amount;
    }
    if (creditLeft == 0) {
      j++;
      if (j < creditors.length) creditLeft = creditors[j].amount;
    }
  }
  return debts;
}

String _vnd(int value) => '${formatDotCount(value)} VND';

class TripExpensesTab extends StatelessWidget {
  const TripExpensesTab({
    super.key,
    required this.trip,
    required this.onAddExpense,
    required this.onOpenSettlement,
  });

  final Trip trip;
  final VoidCallback onAddExpense;
  final VoidCallback onOpenSettlement;

  @override
  Widget build(BuildContext context) {
    final total = trip.totalExpenseVnd;
    final budget = trip.budgetLimitVnd;
    final over = budget > 0 && total > budget;
    final categories = expenseCategoryTotals(trip);
    final balances = memberBalances(trip);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // --- Đã chi / ngân sách -----------------------------------
          Text(
            AppStrings.of(context, 'spentLabel'),
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              maxLines: 1,
              text: TextSpan(
                style: TextStyle(
                  fontFamily: 'BeVietnamPro',
                  color: AppColors.textPrimary(context),
                ),
                children: [
                  TextSpan(
                    text: _vnd(total),
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (budget > 0)
                    TextSpan(
                      text: '  /  ${_vnd(budget)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (budget > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (total / budget).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.border(context),
                color: over ? AppColors.error : AppColors.primaryFilled,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              over
                  ? '${AppStrings.of(context, 'overBudget')} '
                        '${_vnd(total - budget)}'
                  : '${AppStrings.of(context, 'remainingLabel')} '
                        '${_vnd(budget - total)} · '
                        '${_vnd(trip.perPersonVnd)}/'
                        '${AppStrings.of(context, 'perPerson')}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: over
                    ? AppColors.error
                    : AppColors.textSecondary(context),
              ),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text(
              '${_vnd(trip.perPersonVnd)}/'
              '${AppStrings.of(context, 'perPerson')} · '
              '${trip.expenses.length} '
              '${AppStrings.of(context, 'expenseItems')}',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 22),

          // --- Donut theo nhóm chi ----------------------------------
          if (categories.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                AppStrings.of(context, 'noExpensesYet'),
                style: TextStyle(color: AppColors.textSecondary(context)),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _ExpenseDonut(categories: categories, total: total),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      for (final entry in categories)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: expenseCategoryColor(entry.key),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Tên nhóm + số tiền xếp dọc: để ngang
                              // một hàng thì tên bị số tiền ép thành
                              // "Hoạt đ..." / "Di chuy..." trên màn hẹp.
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      expenseCategoryLabel(
                                        context,
                                        entry.key,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        _vnd(entry.value),
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textSecondary(
                                            context,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                total > 0
                                    ? '${(entry.value * 100 / total).round()}%'
                                    : '0%',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 26),

          // --- Công nợ nhóm -----------------------------------------
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.of(context, 'groupDebts'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('who_pays_whom_button'),
                onPressed: () => _showWhoPaysWhom(context, balances),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  side: BorderSide(color: AppColors.border(context)),
                  backgroundColor: AppColors.cardBg(context),
                ),
                icon: Icon(
                  Icons.swap_horiz,
                  size: 18,
                  color: AppColors.textPrimary(context),
                ),
                label: Text(
                  AppStrings.of(context, 'whoPaysWhom'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final balance in balances) _MemberBalanceRow(balance: balance),
          const SizedBox(height: 22),

          // --- Khoản chi --------------------------------------------
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.of(context, 'expensesHeading'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onAddExpense,
                icon: const Icon(Icons.add, size: 18),
                label: Text(AppStrings.of(context, 'addExpense')),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (trip.expenses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                AppStrings.of(context, 'noExpensesInTrip'),
                style: TextStyle(color: AppColors.textSecondary(context)),
              ),
            )
          else
            for (final e in trip.expenses)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: expenseCategoryColor(e.category),
                      shape: BoxShape.circle,
                    ),
                  ),
                  title: Text(
                    e.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${expenseCategoryLabel(context, e.category)} · '
                    '${e.paidBy} · ${e.dateLabel}',
                  ),
                  trailing: Text(
                    formatVndShort(e.amountVnd),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  void _showWhoPaysWhom(BuildContext context, List<MemberBalance> balances) {
    final debts = simplifiedDebts(balances);
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.of(context, 'whoPaysWhom'),
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(sheetContext),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.of(sheetContext, 'settlementSheetSub'),
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary(sheetContext),
                ),
              ),
              const SizedBox(height: 14),
              if (debts.isEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.check_circle,
                    color: AppColors.success,
                  ),
                  title: Text(AppStrings.of(sheetContext, 'allBalanced')),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: debts.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final d = debts[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.arrow_right_alt,
                          color: AppColors.primaryFilled,
                        ),
                        title: Text(
                          '${d.from} → ${d.to}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: Text(
                          _vnd(d.amountVnd),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  onOpenSettlement();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(
                  AppStrings.of(sheetContext, 'fullSettlement'),
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberBalanceRow extends StatelessWidget {
  const _MemberBalanceRow({required this.balance});

  final MemberBalance balance;

  @override
  Widget build(BuildContext context) {
    final net = balance.netVnd;
    final (amountColor, status) = switch (net) {
      > 0 => (AppColors.success, AppStrings.of(context, 'receivable')),
      < 0 => (AppColors.warning, AppStrings.of(context, 'stillOwes')),
      _ => (
        AppColors.textSecondary(context),
        AppStrings.of(context, 'settledDone'),
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppAvatar(
            name: balance.name,
            imagePath: balance.avatar.isEmpty ? null : balance.avatar,
            radius: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  balance.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                // Một dòng trọn vẹn, co chữ nhẹ khi hẹp: không để
                // "VND" bị đẩy lẻ xuống dòng dưới.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${AppStrings.of(context, 'paidLabel')} '
                    '${_vnd(balance.paidVnd)}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${AppStrings.of(context, 'shareLabel')} '
                    '${_vnd(balance.shareVnd)}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  _vnd(net.abs()),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: amountColor,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                status,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Donut theo tỉ lệ nhóm chi, tâm ghi "VND" như bản tham chiếu.
class _ExpenseDonut extends StatelessWidget {
  const _ExpenseDonut({required this.categories, required this.total});

  final List<MapEntry<String, int>> categories;
  final int total;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('expense_donut'),
      width: 116,
      height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(116, 116),
            painter: _DonutPainter(
              categories: categories,
              total: total,
              trackColor: AppColors.border(context),
            ),
          ),
          Text(
            'VND',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.categories,
    required this.total,
    required this.trackColor,
  });

  final List<MapEntry<String, int>> categories;
  final int total;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 24.0;
    final rect =
        Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (total <= 0) return;

    var start = -math.pi / 2;
    for (final entry in categories) {
      final sweep = entry.value / total * math.pi * 2;
      // Khe hở nhỏ giữa các cung cho dễ đọc, trừ cung quá bé.
      final gap = sweep > 0.06 ? 0.03 : 0.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = expenseCategoryColor(entry.key);
      canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.categories != categories ||
      oldDelegate.total != total ||
      oldDelegate.trackColor != trackColor;
}
