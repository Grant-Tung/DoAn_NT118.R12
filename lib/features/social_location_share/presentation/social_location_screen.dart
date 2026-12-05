import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/social_location_provider.dart';
import '../data/social_location_models.dart';

/// Chia sẻ vị trí xã hội (P1-11):
/// - Vị trí của tôi (GPS thật) + ai được xem + vùng riêng tư.
/// - Bạn bè quanh đây: backend CHƯA có endpoint vị trí trực tiếp nên chỉ
///   hiển thị ghi chú, không bịa vị trí bạn bè.
/// - Dán link mạng xã hội (TikTok/Instagram/...) → nhận diện địa điểm
///   (backend MOCK — gợi ý lấy từ dữ liệu địa điểm có sẵn).
/// - Vị trí được chia sẻ (hướng 3): mở app bằng link
///   `ondetour://location?lat=..&lng=..` thì hiện thẻ vị trí đó ở đầu màn
///   hình, kèm nút sao chép tọa độ.
class SocialLocationScreen extends ConsumerStatefulWidget {
  const SocialLocationScreen({super.key, this.sharedLat, this.sharedLng});

  final double? sharedLat;
  final double? sharedLng;

  @override
  ConsumerState<SocialLocationScreen> createState() =>
      _SocialLocationScreenState();
}

class _SocialLocationScreenState extends ConsumerState<SocialLocationScreen> {
  final _linkCtrl = TextEditingController();
  bool _submittingLink = false;

  @override
  void dispose() {
    _linkCtrl.dispose();
    super.dispose();
  }

  String get _myLocationLink {
    final state = ref.read(socialLocationProvider);
    if (state.myLat == null || state.myLng == null) return '';
    return 'ondetour://location?lat=${state.myLat}&lng=${state.myLng}';
  }

  Future<void> _submitLink() async {
    final url = _linkCtrl.text.trim();
    if (url.isEmpty) {
      showTopAppToast(context, 'Dán link TikTok/Instagram/... trước đã');
      return;
    }
    if (!url.startsWith('http')) {
      showTopAppToast(context, 'Link phải bắt đầu bằng http(s)://');
      return;
    }
    setState(() => _submittingLink = true);
    final result = await ref
        .read(socialLocationProvider.notifier)
        .submitLink(url);
    if (!mounted) return;
    setState(() => _submittingLink = false);
    if (result.error != null) {
      showTopAppToast(context, result.error!);
    } else {
      _linkCtrl.clear();
      final count = result.job?.candidates.length ?? 0;
      showTopAppToast(
        context,
        count > 0
            ? 'Tìm thấy $count địa điểm gợi ý từ link'
            : 'Link đã xử lý nhưng chưa gợi ý được địa điểm nào',
      );
    }
  }

  Future<void> _addPrivacyZone() async {
    final nameCtrl = TextEditingController(text: 'Nhà riêng');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thêm vùng riêng tư'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên vùng',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Vùng riêng tư có bán kính 200m quanh vị trí hiện tại — '
              'vị trí của bạn trong vùng này sẽ không được chia sẻ.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final error = await ref
        .read(socialLocationProvider.notifier)
        .addPrivacyZoneHere(nameCtrl.text.trim(), 200);
    if (!mounted) return;
    showTopAppToast(
      context,
      error ?? 'Đã thêm vùng riêng tư',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(socialLocationProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Chia sẻ vị trí')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(socialLocationProvider.notifier).load(),
        child: state.isLoading && state.zones.isEmpty && state.jobs.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (widget.sharedLat != null &&
                      widget.sharedLng != null) ...[
                    _buildSharedLocationCard(context),
                    const SizedBox(height: 16),
                  ],
                  _buildMyLocationCard(context, state),
                  const SizedBox(height: 16),
                  _buildFriendsCard(context),
                  const SizedBox(height: 16),
                  _buildSocialLinkCard(context, state),
                ],
              ),
      ),
    );
  }

  /// Thẻ vị trí được chia sẻ qua deep link `ondetour://location?lat&lng`
  /// (hướng 3): chỉ hiện tọa độ + sao chép — chưa có màn bản đồ nhận tọa
  /// độ nên không giả vờ mở bản đồ tới điểm đó.
  Widget _buildSharedLocationCard(BuildContext context) {
    final lat = widget.sharedLat!;
    final lng = widget.sharedLng!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vị trí được chia sẻ',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Vĩ độ ${lat.toStringAsFixed(5)} · Kinh độ ${lng.toStringAsFixed(5)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Một người bạn đã chia sẻ vị trí này với bạn qua link OnDetour.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(
                    text: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                  ),
                );
                showTopAppToast(context, 'Đã sao chép tọa độ');
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Sao chép tọa độ'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyLocationCard(BuildContext context, SocialLocationState state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vị trí của tôi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            if (state.myLat != null && state.myLng != null)
              Text(
                'Vĩ độ ${state.myLat!.toStringAsFixed(5)} · Kinh độ ${state.myLng!.toStringAsFixed(5)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              )
            else if (state.locationError != null)
              Text(
                state.locationError!,
                style: TextStyle(color: AppColors.dangerRed),
              )
            else
              const Text('Chưa lấy vị trí — bấm nút bên dưới để lấy GPS.'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: state.isLocating
                      ? null
                      : () => ref
                            .read(socialLocationProvider.notifier)
                            .locateMe(),
                  icon: const Icon(Icons.my_location, size: 18),
                  label: Text(
                    state.isLocating ? 'Đang lấy…' : 'Lấy vị trí của tôi',
                  ),
                ),
                if (state.myLat != null)
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: _myLocationLink),
                      );
                      showTopAppToast(
                        context,
                        'Đã sao chép link vị trí — gửi cho bạn bè nhé',
                      );
                    },
                    icon: const Icon(Icons.link, size: 18),
                    label: const Text('Sao chép link vị trí'),
                  ),
                if (state.myLat != null)
                  OutlinedButton.icon(
                    onPressed: _addPrivacyZone,
                    icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                    label: const Text('Đặt làm vùng riêng tư'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Ai được xem vị trí của tôi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            RadioGroup<LocationAudience>(
              groupValue: state.audience,
              onChanged: (v) {
                if (v != null) {
                  ref.read(socialLocationProvider.notifier).setAudience(v);
                }
              },
              child: Column(
                children: LocationAudience.values
                    .map(
                      (a) => RadioListTile<LocationAudience>(
                        value: a,
                        title: Text(a.label),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    )
                    .toList(),
              ),
            ),
            if (state.zones.isNotEmpty) ...[
              const Divider(),
              const Text(
                'Vùng riêng tư của tôi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              ...state.zones.map(
                (z) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(z.name),
                  subtitle: Text(
                    '${z.lat.toStringAsFixed(4)}, ${z.lng.toStringAsFixed(4)} · bán kính ${z.radiusM}m',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFriendsCard(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bạn bè quanh đây',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            SizedBox(height: 8),
            Text(
              'Chưa có dữ liệu vị trí bạn bè — backend hiện chưa có '
              'endpoint chia sẻ vị trí trực tiếp giữa người dùng, nên app '
              'không hiển thị vị trí bạn bè trên bản đồ. Khi server có '
              'endpoint, mục này sẽ hiện bạn bè đang ở gần bạn.',
              style: TextStyle(fontSize: 13.5, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialLinkCard(BuildContext context, SocialLocationState state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dán link mạng xã hội',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Dán link TikTok/Instagram/Facebook có địa điểm — app sẽ gợi ý '
              'địa điểm để lưu hoặc tạo lịch trình. Lưu ý: server hiện '
              'chưa trích địa điểm thật từ link, gợi ý lấy từ dữ liệu '
              'địa điểm có sẵn.',
              style: TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _linkCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Link bài đăng / video',
                hintText: 'https://www.tiktok.com/@...',
                prefixIcon: Icon(Icons.link),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submittingLink ? null : _submitLink,
              icon: const Icon(Icons.search),
              label: Text(
                _submittingLink ? 'Đang xử lý…' : 'Nhận diện địa điểm',
              ),
            ),
            if (state.jobs.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Link đã xử lý',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ...state.jobs.map(
                (job) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: AppColors.cardBg(context),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        if (job.candidates.isEmpty)
                          const Text('Không gợi ý được địa điểm nào.')
                        else
                          ...job.candidates.map(
                            (c) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.place_outlined),
                              title: Text(c.name),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                if (c.placeId.isNotEmpty) {
                                  context.push('/place/${c.placeId}');
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
