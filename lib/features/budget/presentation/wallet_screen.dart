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

/// Ví, Sao, AI Credits & Quyết toán Splitwise (mục 4.5 & 4.11 đặc tả).
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final trips = ref.watch(tripListProvider);
    final walletAsync = ref.watch(walletProvider);
    final fallbackTotal = trips.fold<int>(0, (s, t) => s + t.totalExpenseVnd);

    return Scaffold(
      appBar: AppBar(title: const Text('Ví & Quyết toán')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(walletProvider),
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
                      _WalletStat(
                        '✨ (chưa rõ tên)',
                        '${user?.aiCredits ?? w.aiCredits}',
                      ),
                      _WalletStat('Tổng chi', formatVndShort(w.totalExpenseVnd)),
                    ],
                  ),
                  loading: () => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _WalletStat('Sao', '${user?.stars ?? 0} ★'),
                      _WalletStat(
                        '✨ (chưa rõ tên)',
                        '${user?.aiCredits ?? 500}',
                      ),
                      _WalletStat('Tổng chi', formatVndShort(fallbackTotal)),
                    ],
                  ),
                  error: (_, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _WalletStat('Sao', '${user?.stars ?? 0} ★'),
                      _WalletStat(
                        '✨ (chưa rõ tên)',
                        '${user?.aiCredits ?? 500}',
                      ),
                      _WalletStat('Tổng chi', formatVndShort(fallbackTotal)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Quyết toán nhóm',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            walletAsync.when(
              data: (w) {
                if (w.settlements.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.check_circle, color: AppColors.greenPin),
                      title: Text('Không có khoản nợ nào cần quyết toán'),
                    ),
                  );
                }
                return Column(
                  children: w.settlements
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
                              child: Text('${formatVndShort(s.amountVnd)} · Nhắc'),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Card(
                child: ListTile(title: Text('Không tải được quyết toán: $e')),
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
                                title: Text(
                                  '${r.fromUserId} nợ ${r.toUserId}',
                                ),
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
                                            .read(
                                              settlementProvider.notifier,
                                            )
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
                    child: ListTile(
                      title: Text('Không tải được nhắc nợ: $e'),
                    ),
                  ),
                ),
            const SizedBox(height: 16),
            Card(
              color: AppColors.onboardingLightBlue,
              child: ListTile(
                leading: const Icon(LucideIcons.crown, color: Color(0xFFF59E0B)),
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
