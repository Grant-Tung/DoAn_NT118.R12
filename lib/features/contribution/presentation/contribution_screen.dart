import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/contribution_provider.dart';

/// Đóng góp địa điểm + đề xuất sửa địa điểm (P1-7).
///
/// Tab 1: dán link Google Maps → kiểm tra trùng → gửi duyệt.
/// Tab 2: đóng góp và đề xuất sửa của tôi, kèm trạng thái duyệt.
class ContributionScreen extends ConsumerStatefulWidget {
  const ContributionScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<ContributionScreen> createState() =>
      _ContributionScreenState();
}

class _ContributionScreenState extends ConsumerState<ContributionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _urlCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  bool get _isMapsUrl {
    final url = _urlCtrl.text.trim().toLowerCase();
    return url.contains('google.com/maps') ||
        url.contains('goo.gl/maps') ||
        url.contains('maps.app.goo.gl');
  }

  Future<void> _submit() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      showTopAppToast(context, 'Dán link Google Maps của địa điểm trước đã');
      return;
    }
    if (!_isMapsUrl) {
      showTopAppToast(
        context,
        'Link này không giống link Google Maps — kiểm tra lại nhé',
      );
      return;
    }
    setState(() => _submitting = true);
    final error = await ref
        .read(contributionProvider.notifier)
        .submitContribution(url);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (error == null) {
      _urlCtrl.clear();
      showTopAppToast(context, 'Đã gửi đóng góp — chờ duyệt nhé');
      _tabController.animateTo(1);
    } else if (error.startsWith('duplicate:')) {
      showTopAppToast(context, 'Địa điểm này đã được đóng góp trước đó');
    } else {
      showTopAppToast(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(contributionProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đóng góp địa điểm'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Đóng góp mới'),
            Tab(text: 'Của tôi'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSubmitTab(context),
          _buildMineTab(context, state),
        ],
      ),
    );
  }

  Widget _buildSubmitTab(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tìm được chỗ hay chưa có trên OnDetour? Dán link Google Maps '
            'của địa điểm đó, đội ngũ sẽ kiểm tra và thêm vào bản đồ.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Link Google Maps',
              hintText: 'https://maps.app.goo.gl/...',
              prefixIcon: Icon(Icons.add_location_alt_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: Text(_submitting ? 'Đang gửi…' : 'Gửi đóng góp'),
          ),
          const SizedBox(height: 16),
          Card(
            color: AppColors.onboardingLightBlue,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Mẹo: mở Google Maps → chọn địa điểm → Chia sẻ → Sao chép '
                'đường liên kết, rồi dán vào đây. Hệ thống tự kiểm tra '
                'trùng trước khi gửi duyệt.',
                style: TextStyle(fontSize: 13, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMineTab(BuildContext context, ContributionState state) {
    if (state.isLoading && state.contributions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null &&
        state.contributions.isEmpty &&
        state.placeEdits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(state.error!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(contributionProvider.notifier).loadMine(),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }
    if (state.contributions.isEmpty && state.placeEdits.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Bạn chưa có đóng góp nào — gửi link Google Maps ở tab '
            '“Đóng góp mới” nhé.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(contributionProvider.notifier).loadMine(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (state.contributions.isNotEmpty) ...[
            const Text(
              'Đóng góp địa điểm',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            ...state.contributions.map(
              (c) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.add_location_alt_outlined),
                  title: Text(
                    c.mapsUrl,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    c.createdAt?.substring(0, 10) ?? '',
                  ),
                  trailing: _StatusChip(c.statusLabel, c.isApproved),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (state.placeEdits.isNotEmpty) ...[
            const Text(
              'Đề xuất sửa địa điểm',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            ...state.placeEdits.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.edit_location_alt_outlined),
                  title: Text('${e.field}: ${e.suggestedValue}'),
                  subtitle: Text(
                    e.placeName ?? 'Địa điểm ${e.placeId}',
                  ),
                  trailing: _StatusChip(
                    e.statusLabel,
                    e.status == 'approved',
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.label, this.isApproved);

  final String label;
  final bool isApproved;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      backgroundColor: isApproved
          ? AppColors.onboardingLightBlue
          : AppColors.cardBg(context),
      side: BorderSide.none,
      padding: EdgeInsets.zero,
    );
  }
}
