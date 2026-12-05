import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../application/stars_provider.dart';
import '../data/stars_models.dart';

/// Trung tâm sao + ví AI credits (P1-13).
/// Số dư + lịch sử lấy từ server (`/me/stars`, `/me/ai-credits`).
/// Quy tắc hiển thị chỉ gồm những gì đặc tả/backend đã xác nhận:
/// mở trip mới tốn 10 sao, tối đa 50 sao/ngày, thưởng check-in theo mức
/// xác thực (công thức cụ thể trong backend vẫn là PLACEHOLDER nên không
/// ghi số). AI Trip hiện miễn phí (cost = 0, quyết định đã chốt).
class StarsScreen extends ConsumerStatefulWidget {
  const StarsScreen({super.key});

  @override
  ConsumerState<StarsScreen> createState() => _StarsScreenState();
}

class _StarsScreenState extends ConsumerState<StarsScreen> {
  int _tab = 0; // 0 = Sao · 1 = AI Credits

  void _openExchangeSheet(int balance) {
    final ctrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Đổi sao',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Server hiện chưa công bố đổi sao lấy quyền lợi gì '
              '(StarExchangeTerms chưa rõ). Thao tác này chỉ trừ sao khỏi '
              'ví của bạn và ghi lại giao dịch, không nhận lại gì cụ thể.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary(sheetCtx),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Số sao muốn đổi (tối đa $balance)',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  final amount = int.tryParse(ctrl.text.trim()) ?? 0;
                  if (amount <= 0 || amount > balance) {
                    showTopAppToast(
                      context,
                      'Nhập số sao từ 1 đến $balance.',
                    );
                    return;
                  }
                  Navigator.of(sheetCtx).pop();
                  final err = await ref
                      .read(starsProvider.notifier)
                      .exchangeStars(amount);
                  if (!mounted) return;
                  showTopAppToast(
                    context,
                    err ?? 'Đã đổi $amount sao (theo server).',
                  );
                },
                child: const Text('Xác nhận đổi sao'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(starsProvider);
    final stars = state.stars;
    final credits = state.credits;

    return Scaffold(
      appBar: AppBar(title: const Text('Trung tâm sao')),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(starsProvider.notifier).loadAll(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: _BalanceCard(
                    icon: Icons.star,
                    iconColor: Colors.amber,
                    label: 'Sao của tôi',
                    value: stars == null ? '…' : '${stars.balance}',
                    onTap: () => setState(() => _tab = 0),
                    selected: _tab == 0,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BalanceCard(
                    icon: Icons.auto_awesome,
                    iconColor: AppColors.primary,
                    label: 'AI credits',
                    value: credits == null ? '…' : '${credits.balance}',
                    onTap: () => setState(() => _tab = 1),
                    selected: _tab == 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SegmentedToggle(
              options: const ['Lịch sử sao', 'Lịch sử AI credits'],
              selectedIndex: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),
            if (state.isLoading && stars == null)
              const Center(child: CircularProgressIndicator())
            else if (state.error != null && stars == null)
              Center(child: Text(state.error!))
            else if (_tab == 0)
              _StarHistorySection(
                stars: stars,
                onExchange: stars == null
                    ? null
                    : () => _openExchangeSheet(stars.balance),
              )
            else
              _CreditHistorySection(
                credits: credits,
                transactions: state.creditTransactions,
              ),
            const SizedBox(height: 24),
            const _RulesCard(),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
    required this.selected,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
          border: selected
              ? Border.all(color: AppColors.primary, width: 1.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarHistorySection extends StatelessWidget {
  const _StarHistorySection({required this.stars, required this.onExchange});

  final StarWallet? stars;
  final VoidCallback? onExchange;

  @override
  Widget build(BuildContext context) {
    final tx = stars?.transactions ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Lịch sử sao',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: onExchange,
              child: const Text('Đổi sao'),
            ),
          ],
        ),
        if (tx.isEmpty)
          const AppEmptyState(
            icon: Icons.star_outline,
            title: 'Chưa có giao dịch sao nào',
            subtitle: 'Sao sẽ xuất hiện ở đây khi bạn check-in '
                'hoặc đổi sao.',
          )
        else
          ...tx.map(
            (t) => _TxTile(
              title: t.reasonLabel,
              date: t.createdAt,
              amount: t.amount,
              suffix: '★',
            ),
          ),
      ],
    );
  }
}

class _CreditHistorySection extends StatelessWidget {
  const _CreditHistorySection({
    required this.credits,
    required this.transactions,
  });

  final AiCreditWallet? credits;
  final List<AiCreditTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Tạo lịch trình bằng AI hiện miễn phí (0 credit) — '
            'giá thật chờ đối chiếu traffic app gốc.',
            style: TextStyle(fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Lịch sử AI credits',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        if (transactions.isEmpty)
          const AppEmptyState(
            icon: Icons.auto_awesome_outlined,
            title: 'Chưa có giao dịch AI credits nào',
            subtitle: 'AI Trip hiện miễn phí nên chưa có giao dịch nào.',
          )
        else
          ...transactions.map(
            (t) => _TxTile(
              title: t.reasonLabel,
              date: t.createdAt,
              amount: t.amount,
              suffix: '✨',
            ),
          ),
      ],
    );
  }
}

class _TxTile extends StatelessWidget {
  const _TxTile({
    required this.title,
    required this.date,
    required this.amount,
    required this.suffix,
  });

  final String title;
  final DateTime? date;
  final int amount;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final positive = amount > 0;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: date == null
          ? null
          : Text('${date!.day}/${date!.month}/${date!.year}'),
      trailing: Text(
        '${positive ? '+' : ''}$amount $suffix',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: positive ? Colors.green : AppColors.textPrimary(context),
        ),
      ),
    );
  }
}

/// Quy tắc kiếm/tiêu sao — chỉ ghi những gì đặc tả + backend đã xác nhận.
class _RulesCard extends StatelessWidget {
  const _RulesCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cách kiếm & dùng sao',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 10),
          _RuleRow('Mở chuyến đi mới', '−10 sao'),
          _RuleRow('Check-in', 'Thưởng theo mức xác thực, tối đa 50 sao/ngày'),
          _RuleRow('Hoàn thành quest', 'Thưởng theo quest'),
          _RuleRow('Đánh giá địa điểm', 'Cộng sao khi đánh giá được ghi nhận'),
          SizedBox(height: 8),
          Text(
            'Mức thưởng check-in cụ thể chưa được app gốc công bố — '
            'con số trong backend hiện chỉ là tạm tính, chưa hiển thị ở đây.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.star, size: 16, color: Colors.amber),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          // Giá trị dài (vd "Thưởng theo mức xác thực, tối đa 50
          // sao/ngày") phải được co + xuống dòng thay vì tràn phải
          // 70px ở 360 (110px ở 320).
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
