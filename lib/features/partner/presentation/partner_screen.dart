import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/partner_provider.dart';
import '../data/partner_models.dart';

/// Trang đối tác (P2-1): hồ sơ + hoạt động + khách sạn + inbox khách +
/// đánh giá. Backend có sẵn nhóm `/partner` + `/partner-onboarding`.
/// LƯU Ý: backend KHÔNG có endpoint doanh thu / số đơn / thống kê nên
/// dashboard không hiển thị doanh thu (không bịa số).
class PartnerScreen extends ConsumerStatefulWidget {
  const PartnerScreen({super.key});

  @override
  ConsumerState<PartnerScreen> createState() => _PartnerScreenState();
}

class _PartnerScreenState extends ConsumerState<PartnerScreen> {
  int _tab = 0; // 0 Hoạt động · 1 Khách sạn · 2 Tin nhắn · 3 Đánh giá

  void _openCreateActivity() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    final durationCtrl = TextEditingController();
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Đăng hoạt động mới',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên hoạt động *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Mô tả',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(
                  labelText: 'Thành phố',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Giá (VND, 0 = miễn phí)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: categoryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Danh mục (vd: Tour, Ẩm thực)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: durationCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Thời lượng (phút)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) {
                      showTopAppToast(context, 'Nhập tên hoạt động.');
                      return;
                    }
                    Navigator.of(sheetCtx).pop();
                    final err = await ref
                        .read(partnerProvider.notifier)
                        .createActivity(
                          title: title,
                          description: descCtrl.text.trim(),
                          city: cityCtrl.text.trim(),
                          priceMinor:
                              int.tryParse(priceCtrl.text.trim()) ?? 0,
                          category: categoryCtrl.text.trim(),
                          durationMinutes: int.tryParse(
                            durationCtrl.text.trim(),
                          ),
                        );
                    if (!mounted) return;
                    showTopAppToast(
                      context,
                      err ?? 'Đã đăng hoạt động.',
                    );
                  },
                  child: const Text('Đăng hoạt động'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRedeem() {
    final orderCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Xác nhận khách đã dùng đơn'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nhập mã đơn đặt hoạt động của bạn. Server đổi trạng thái '
              'đơn thành "redeemed".',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: orderCtrl,
              decoration: const InputDecoration(
                labelText: 'Mã đơn đặt',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final orderId = orderCtrl.text.trim();
              if (orderId.isEmpty) {
                showTopAppToast(context, 'Nhập mã đơn đặt.');
                return;
              }
              Navigator.pop(dlgCtx);
              final err = await ref
                  .read(partnerProvider.notifier)
                  .redeemOrder(orderId);
              if (!mounted) return;
              showTopAppToast(context, err ?? 'Đã xác nhận đơn $orderId.');
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerProvider);
    final profile = state.profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đối tác'),
        actions: [
          if (state.isApproved)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner_outlined),
              tooltip: 'Xác nhận đơn đã dùng',
              onPressed: _openRedeem,
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(partnerProvider.notifier).loadAll(),
        child: state.isLoading && profile == null
            ? const Center(child: CircularProgressIndicator())
            : state.error != null && profile == null
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(state.error!),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () =>
                        ref.read(partnerProvider.notifier).loadAll(),
                    child: const Text('Thử lại'),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ProfileCard(profile: profile),
                  const SizedBox(height: 16),
                  if (profile == null) ...[
                    const Text(
                      'Đăng hoạt động, khách sạn và nhận đơn đặt trên '
                      'OnDetour. Hồ sơ được duyệt thủ công phía server.',
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.push('/partner/onboarding'),
                        child: const Text('Đăng ký làm đối tác'),
                      ),
                    ),
                  ] else if (profile.isPending) ...[
                    const Text(
                      'Hồ sơ của bạn đang chờ duyệt. Bạn chưa đăng được '
                      'hoạt động — hãy quay lại sau khi được duyệt.',
                    ),
                  ] else if (profile.isRejected) ...[
                    const Text(
                      'Hồ sơ của bạn đã bị từ chối. Bạn có thể đăng ký lại '
                      'với thông tin đầy đủ hơn.',
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.push('/partner/onboarding'),
                        child: const Text('Đăng ký lại'),
                      ),
                    ),
                  ] else ...[
                    _TabBar(
                      tab: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 12),
                    if (_tab == 0) _ActivitiesTab(state: state),
                    if (_tab == 1) _HotelsTab(state: state),
                    if (_tab == 2) _ConversationsTab(state: state),
                    if (_tab == 3) _ReviewsTab(state: state),
                    const SizedBox(height: 16),
                    if (_tab == 0)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _openCreateActivity,
                          icon: const Icon(Icons.add),
                          label: const Text('Đăng hoạt động mới'),
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Lưu ý: backend hiện chưa có endpoint doanh thu hay '
                    'thống kê đơn đặt, nên trang này không hiển thị doanh '
                    'thu.',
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final PartnerProfile? profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary.withValues(alpha: 0.15),
            child: Icon(
              Icons.storefront_outlined,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile?.organization ?? 'Chưa là đối tác',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile?.statusLabel ?? 'Đăng ký để đăng dịch vụ',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tab, required this.onChanged});

  final int tab;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Hoạt động', 'Khách sạn', 'Tin nhắn', 'Đánh giá'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < labels.length - 1 ? 8 : 0),
              child: ChoiceChip(
                label: Text(labels[i]),
                selected: tab == i,
                onSelected: (_) => onChanged(i),
              ),
            ),
          ),
      ],
    );
  }
}

class _ActivitiesTab extends StatelessWidget {
  const _ActivitiesTab({required this.state});

  final PartnerState state;

  @override
  Widget build(BuildContext context) {
    if (state.activities.isEmpty) {
      return const Text('Bạn chưa đăng hoạt động nào.');
    }
    return Column(
      children: [
        for (final a in state.activities)
          Card(
            child: ListTile(
              title: Text(a.title),
              subtitle: Text(
                '${a.city.isEmpty ? '' : '${a.city} · '}${a.priceLabel}'
                '${a.rating > 0 ? ' · ★${a.rating}' : ''}',
              ),
              trailing: Text('${a.reviewCount} đánh giá'),
            ),
          ),
      ],
    );
  }
}

class _HotelsTab extends StatelessWidget {
  const _HotelsTab({required this.state});

  final PartnerState state;

  @override
  Widget build(BuildContext context) {
    if (state.hotels.isEmpty) {
      return const Text(
        'Bạn chưa có khách sạn nào. Khách sạn được tạo phía server — '
        'app hiện chỉ xem danh sách qua GET /partner/hotels (backend chưa '
        'có endpoint tạo khách sạn cho đối tác).',
      );
    }
    return Column(
      children: [
        for (final h in state.hotels)
          Card(
            child: ListTile(
              title: Text(h.name),
              subtitle: Text(
                '${h.city.isEmpty ? '' : '${h.city} · '}${h.priceLabel}',
              ),
              trailing: Text('${h.reviewCount} đánh giá'),
            ),
          ),
      ],
    );
  }
}

class _ConversationsTab extends StatelessWidget {
  const _ConversationsTab({required this.state});

  final PartnerState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.templates.isNotEmpty) ...[
          const Text(
            'Mẫu tin nhắn nhanh',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final t in state.templates)
            Card(
              child: ListTile(
                title: Text(t.title),
                subtitle: Text(t.text),
              ),
            ),
          const SizedBox(height: 12),
        ],
        if (state.conversations.isEmpty)
          const Text('Chưa có hội thoại nào với khách.')
        else
          for (final c in state.conversations)
            Card(
              child: ListTile(
                title: Text(
                  c.title.isEmpty ? 'Hội thoại ${c.id}' : c.title,
                ),
                subtitle: Text(
                  c.lastMessage.isEmpty ? 'Chưa có tin nhắn' : c.lastMessage,
                ),
              ),
            ),
      ],
    );
  }
}

class _ReviewsTab extends StatelessWidget {
  const _ReviewsTab({required this.state});

  final PartnerState state;

  @override
  Widget build(BuildContext context) {
    if (state.reviews.isEmpty) {
      return const Text(
        'Chưa có đánh giá nào. (Backend hiện luôn trả danh sách rỗng cho '
        'GET /partner/reviews.)',
      );
    }
    return Column(
      children: [
        for (final r in state.reviews)
          Card(
            child: ListTile(
              title: Text(r.authorName.isEmpty ? 'Khách' : r.authorName),
              subtitle: Text(r.text),
              trailing: Text('★${r.rating}'),
            ),
          ),
      ],
    );
  }
}
