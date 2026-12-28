import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../profile/application/profile_provider.dart';
import '../../profile/data/profile_repository.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';

/// Thành viên của chuyến đi — mở từ chi tiết chuyến, không phải tab
/// riêng. Mã mời/QR nằm gần đầu để chia sẻ nhanh khi demo; mời theo
/// tên, duyệt yêu cầu xin vào và xóa chuyến (cuối sheet) ở phía dưới.
void showTripMembersSheet(BuildContext context, WidgetRef ref, Trip trip) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _TripMembersSheet(trip: trip),
  );
}

class _TripMembersSheet extends ConsumerStatefulWidget {
  const _TripMembersSheet({required this.trip});

  final Trip trip;

  @override
  ConsumerState<_TripMembersSheet> createState() => _TripMembersSheetState();
}

class _TripMembersSheetState extends ConsumerState<_TripMembersSheet> {
  final _searchCtrl = TextEditingController();
  List<SearchedUser> _results = [];
  bool _searching = false;
  List<TripAccessRequest> _requests = [];
  List<TripInvitation> _myInvitations = [];
  bool _loadingLists = true;

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLists() async {
    final notifier = ref.read(tripListProvider.notifier);
    final requests = await notifier.pendingAccessRequests();
    final invitations = await notifier.pendingInvitations();
    if (!mounted) return;
    setState(() {
      _requests = requests.where((r) => r.tripId == widget.trip.id).toList();
      _myInvitations = invitations
          .where((i) => i.tripId == widget.trip.id)
          .toList();
      _loadingLists = false;
    });
  }

  Future<void> _search() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() => _searching = true);
    final results = await ref.read(profileProvider.notifier).searchUsers(q);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = results;
    });
  }

  Future<void> _invite(SearchedUser user) async {
    final ok = await ref
        .read(tripListProvider.notifier)
        .inviteMember(widget.trip.id, user.id);
    if (!mounted) return;
    showTopAppToast(
      context,
      ok
          ? 'Đã gửi lời mời cho ${user.displayName.isNotEmpty ? user.displayName : user.username}'
          : 'Chưa gửi được lời mời. Có thể người này đã ở trong chuyến đi, hoặc bạn không có quyền mời.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => SingleChildScrollView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: SizedBox(
                width: 40,
                height: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Thành viên (${trip.members.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text(
              'Mời bạn bè bằng mã bên dưới, hoặc tìm theo tên.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Mã mời',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (trip.inviteCode.isNotEmpty)
                  QrImageView(
                    data: trip.inviteCode,
                    size: 96,
                    backgroundColor: Colors.white,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip.inviteCode.isEmpty
                            ? 'Chuyến đi này chưa có mã mời.'
                            : 'Mã mời: ${trip.inviteCode}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Bạn bè nhập mã này ở màn "Tham gia chuyến đi" để vào chuyến.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      if (trip.inviteCode.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: trip.inviteCode),
                            );
                            showTopAppToast(context, 'Đã sao chép mã mời');
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Sao chép mã'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'Đang trong chuyến đi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            ...trip.members.map(
              (m) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text(
                    m.name.isNotEmpty ? m.name[0].toUpperCase() : '?',
                  ),
                ),
                title: Text(m.name.replaceAll('(Chủ trip)', '(Chủ chuyến)')),
                trailing: Chip(
                  label: Text(
                    m.role == 'owner'
                        ? 'Chủ chuyến'
                        : m.role == 'admin'
                        ? 'Quản trị'
                        : m.role == 'editor'
                        ? 'Biên tập'
                        : 'Xem',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const Divider(height: 24),
            const Text(
              'Mời thành viên mới',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Tìm theo tên hoặc tên đăng nhập...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _searching ? null : _search,
                  icon: _searching
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                ),
              ],
            ),
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 8),
              ..._results.map(
                (u) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text(
                      (u.displayName.isNotEmpty ? u.displayName : u.username)
                          .characters
                          .first
                          .toUpperCase(),
                    ),
                  ),
                  title: Text(
                    u.displayName.isNotEmpty ? u.displayName : u.username,
                  ),
                  subtitle: Text('@${u.username}'),
                  trailing: FilledButton(
                    onPressed: () => _invite(u),
                    child: const Text('Mời'),
                  ),
                ),
              ),
            ],
            if (_loadingLists)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (_requests.isNotEmpty) ...[
                const Divider(height: 24),
                const Text(
                  'Yêu cầu xin vào chuyến đi',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ..._requests.map(
                  (r) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Người dùng ${r.requesterId}'),
                    subtitle: r.message != null ? Text(r.message!) : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () async {
                            final ok = await ref
                                .read(tripListProvider.notifier)
                                .respondAccessRequest(r.id, true);
                            if (!mounted) return;
                            if (ok) {
                              setState(
                                () =>
                                    _requests.removeWhere((x) => x.id == r.id),
                              );
                              await ref.read(tripListProvider.notifier).load();
                            }
                            showTopAppToast(
                              context,
                              ok ? 'Đã duyệt yêu cầu' : 'Duyệt thất bại.',
                            );
                          },
                          child: const Text('Duyệt'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final ok = await ref
                                .read(tripListProvider.notifier)
                                .respondAccessRequest(r.id, false);
                            if (!mounted) return;
                            if (ok) {
                              setState(
                                () =>
                                    _requests.removeWhere((x) => x.id == r.id),
                              );
                            }
                            showTopAppToast(
                              context,
                              ok ? 'Đã từ chối yêu cầu' : 'Thất bại.',
                            );
                          },
                          child: const Text('Từ chối'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_myInvitations.isNotEmpty) ...[
                const Divider(height: 24),
                const Text(
                  'Lời mời vào chuyến đi này đang chờ bạn',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ..._myInvitations.map(
                  (inv) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      inv.tripTitle.isNotEmpty
                          ? inv.tripTitle
                          : 'Lời mời vào chuyến đi',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () async {
                            final ok = await ref
                                .read(tripListProvider.notifier)
                                .respondInvitation(inv.id, true);
                            if (!mounted) return;
                            if (ok) {
                              setState(
                                () => _myInvitations.removeWhere(
                                  (x) => x.id == inv.id,
                                ),
                              );
                              await ref.read(tripListProvider.notifier).load();
                            }
                            showTopAppToast(
                              context,
                              ok
                                  ? 'Đã vào chuyến đi'
                                  : 'Chưa vào được chuyến đi.',
                            );
                          },
                          child: const Text('Vào chuyến'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final ok = await ref
                                .read(tripListProvider.notifier)
                                .respondInvitation(inv.id, false);
                            if (!mounted) return;
                            if (ok) {
                              setState(
                                () => _myInvitations.removeWhere(
                                  (x) => x.id == inv.id,
                                ),
                              );
                            }
                            showTopAppToast(
                              context,
                              ok ? 'Đã từ chối lời mời' : 'Thất bại.',
                            );
                          },
                          child: const Text('Từ chối'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
            const Divider(height: 24),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Xóa chuyến đi?'),
                      content: Text(
                        'Xóa "${trip.title}" vĩnh viễn. Chỉ chủ chuyến mới xóa được.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Hủy'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.dangerRed,
                          ),
                          child: const Text('Xóa chuyến'),
                        ),
                      ],
                    ),
                  );
                  if (confirm != true || !context.mounted) return;
                  final ok = await ref
                      .read(tripListProvider.notifier)
                      .deleteTrip(trip.id);
                  if (!context.mounted) return;
                  if (ok) {
                    Navigator.pop(context);
                    context.pop();
                    showTopAppToast(context, 'Đã xóa chuyến đi');
                  } else {
                    showTopAppToast(
                      context,
                      'Chưa xóa được — chỉ chủ chuyến mới xóa được chuyến đi này.',
                    );
                  }
                },
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppColors.dangerRed,
                ),
                label: const Text(
                  'Xóa chuyến đi',
                  style: TextStyle(color: AppColors.dangerRed),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
