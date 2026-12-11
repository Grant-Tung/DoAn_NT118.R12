import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trips/application/public_trips_provider.dart';
import '../application/search_provider.dart';
import '../data/search_models.dart';

/// Tìm kiếm tổng (Task 10): một ô tìm địa điểm / món ăn / chuyến đi /
/// bài đăng / người dùng. Demo offline chạy trên MockCatalog + chuyến/
/// bài lưu local, khớp không dấu tiếng Việt ("da lat" ra Đà Lạt);
/// lịch sử lưu `tp_v1_search_history`, xóa được từng mục/toàn bộ.
/// Tìm user có nút Theo dõi và Chặn như trước.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();

  // 6 chip lọc: "Chuyến đi" là chip thứ 6 (index 5).
  static const _filters = [
    'Tất cả',
    'Địa điểm',
    'Bài đăng',
    'Người dùng',
    'Món ăn',
    'Chuyến đi',
  ];

  /// Gợi ý khi ô tìm trống / không có kết quả.
  static const _suggestions = [
    'Đà Lạt',
    'Huế',
    'Hà Nội',
    'cà phê',
    'lẩu gà lá é',
    'săn mây',
    'bún chả',
    'kimdidau',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _runSearch(String value) {
    _ctrl.text = value;
    _ctrl.selection = TextSelection.collapsed(offset: value.length);
    final notifier = ref.read(searchProvider.notifier);
    notifier.setQuery(value);
    notifier.submitQuery(value);
    if (value.trim().isNotEmpty) {
      ref.read(publicTripsProvider.notifier).search(value.trim());
    }
  }

  /// Chạm một kết quả: ghi lịch sử rồi mở đúng màn chi tiết.
  void _openResult(String route) {
    final query = ref.read(searchProvider).query;
    ref.read(searchProvider.notifier).recordHistory(query);
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    final hasQuery = state.query.trim().isNotEmpty;
    final results = state.results;

    // Nhóm Chuyến đi gộp 3 nguồn, bỏ trùng id: kết quả repository
    // (chuyến local + chuyến công khai mẫu), chuyến của tôi đã tải
    // (tripListProvider — gồm chuyến mẫu của tôi), chuyến công khai
    // từ server khi có backend.
    final tripItems = <SearchResultItem>[];
    if (hasQuery) {
      final seen = <String>{};
      void addTrip(SearchResultItem item) {
        if (seen.add(item.id)) tripItems.add(item);
      }

      for (final item in results?.trips ?? const <SearchResultItem>[]) {
        addTrip(item);
      }
      final folded = foldVietnamese(state.query);
      for (final trip in ref.watch(tripListProvider)) {
        if (matchesFolded(folded, [trip.title, trip.destinations.join(' ')])) {
          addTrip(
            SearchResultItem(
              id: trip.id,
              name: trip.title,
              subtitle: [
                if (trip.dateRangeLabel.isNotEmpty) trip.dateRangeLabel,
                if (trip.destinations.isNotEmpty) trip.destinations.join(', '),
              ].join(' · '),
              imageUrl: trip.coverImage.isEmpty ? null : trip.coverImage,
              route: '/trips/${trip.id}',
            ),
          );
        }
      }
      final myTripIds = ref.watch(tripListProvider).map((t) => t.id).toSet();
      for (final trip in ref.watch(publicTripsProvider).searchResults) {
        String dateLabel() {
          String f(DateTime d) => '${d.day}/${d.month}/${d.year}';
          if (trip.startDate != null && trip.endDate != null) {
            return '${f(trip.startDate!)} – ${f(trip.endDate!)}';
          }
          final single = trip.startDate ?? trip.endDate;
          return single == null ? trip.description : f(single);
        }

        addTrip(
          SearchResultItem(
            id: trip.id,
            name: trip.title,
            subtitle: dateLabel(),
            route: myTripIds.contains(trip.id)
                ? '/trips/${trip.id}'
                : '/shared-trip/${trip.id}',
          ),
        );
      }
    }

    final showPlaces =
        (state.filter == 0 || state.filter == 1) &&
        (results?.places.isNotEmpty ?? false);
    final showFoods =
        (state.filter == 0 || state.filter == 4) &&
        (results?.foods.isNotEmpty ?? false);
    final showTrips =
        (state.filter == 0 || state.filter == 5) && tripItems.isNotEmpty;
    final showPosts =
        (state.filter == 0 || state.filter == 2) &&
        (results?.posts.isNotEmpty ?? false);
    final showUsers =
        (state.filter == 0 || state.filter == 3) && state.users.isNotEmpty;
    final anyVisible =
        showPlaces || showFoods || showTrips || showPosts || showUsers;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: notifier.setQuery,
          onSubmitted: (v) {
            notifier.submitQuery(v);
            if (v.trim().isNotEmpty) {
              ref.read(publicTripsProvider.notifier).search(v.trim());
            }
          },
          decoration: InputDecoration(
            hintText: 'Tìm địa điểm, món ăn, chuyến đi, người dùng…',
            border: InputBorder.none,
            suffixIcon: hasQuery
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _ctrl.clear();
                      notifier.setQuery('');
                    },
                  )
                : null,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasQuery) ...[
            // Wrap thay cho cuộn ngang: cả 6 chip đều thấy, không bị cắt.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                _filters.length,
                (i) => AppFilterChip(
                  label: _filters[i],
                  selected: state.filter == i,
                  onTap: () {
                    notifier.setFilter(i);
                    if (i == 5 && state.query.trim().isNotEmpty) {
                      ref
                          .read(publicTripsProvider.notifier)
                          .search(state.query.trim());
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (state.isLoading && !anyVisible)
              const Center(child: CircularProgressIndicator())
            else if (state.error != null && !anyVisible)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Không tải được kết quả tìm kiếm.'),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => notifier.submitQuery(state.query),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
            else if (results == null && !anyVisible)
              const Center(child: Text('Đang tìm…'))
            else if (!anyVisible) ...[
              AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'Không tìm thấy kết quả nào',
                subtitle:
                    'Thử gõ không dấu (vd "da lat"), từ khóa ngắn hơn '
                    'hoặc chọn một gợi ý dưới đây.',
                actionLabel: 'Xóa tìm kiếm',
                onAction: () {
                  _ctrl.clear();
                  notifier.setQuery('');
                },
              ),
              _SuggestionChips(onTap: _runSearch),
            ] else ...[
              if (showPlaces)
                _ResultGroup(
                  title: 'Địa điểm',
                  items: results?.places ?? const <SearchResultItem>[],
                  icon: Icons.place_outlined,
                  onTap: (item) =>
                      _openResult(item.route ?? '/place/${item.id}'),
                ),
              if (showFoods)
                _ResultGroup(
                  title: 'Món ăn',
                  items: results?.foods ?? const <SearchResultItem>[],
                  icon: Icons.restaurant_outlined,
                  onTap: (item) =>
                      _openResult(item.route ?? '/food/${item.id}'),
                ),
              if (showTrips)
                _ResultGroup(
                  title: 'Chuyến đi',
                  items: tripItems,
                  icon: Icons.route_outlined,
                  onTap: (item) =>
                      _openResult(item.route ?? '/trips/${item.id}'),
                ),
              if (showPosts)
                _ResultGroup(
                  title: 'Bài đăng',
                  items: results?.posts ?? const <SearchResultItem>[],
                  icon: Icons.article_outlined,
                  onTap: (item) =>
                      _openResult(item.route ?? '/home/post/${item.id}'),
                ),
              if (showUsers) ...[
                const _GroupLabel('Người dùng'),
                ...state.users.map((u) => _UserRow(user: u)),
              ],
            ],
          ] else ...[
            if (state.history.isNotEmpty) ...[
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Đã tìm gần đây',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => notifier.clearHistory(),
                    child: const Text('Xóa hết'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: state.history
                    .map(
                      (h) => InputChip(
                        avatar: const Icon(Icons.history, size: 16),
                        label: Text(h),
                        onPressed: () => _runSearch(h),
                        onDeleted: () => notifier.removeHistoryItem(h),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        deleteButtonTooltipMessage: 'Xóa khỏi lịch sử',
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
            ],
            const Text(
              'Gợi ý tìm kiếm',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            _SuggestionChips(onTap: _runSearch),
            const SizedBox(height: 20),
            const Text(
              'Gợi ý theo dõi',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (state.discover.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Chưa có gợi ý nào.'),
              )
            else
              ...state.discover.map((u) => _UserRow(user: u)),
          ],
        ],
      ),
    );
  }
}

class _SuggestionChips extends StatelessWidget {
  const _SuggestionChips({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in _SearchScreenState._suggestions)
          ActionChip(
            avatar: const Icon(Icons.trending_up, size: 16),
            label: Text(s),
            onPressed: () => onTap(s),
          ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(
        label,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _ResultGroup extends StatelessWidget {
  const _ResultGroup({
    required this.title,
    required this.items,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final List<SearchResultItem> items;
  final IconData icon;
  final ValueChanged<SearchResultItem> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupLabel(title),
        ...items.map((it) {
          final subtitle = it.subtitle.isNotEmpty
              ? it.subtitle
              : (it.username == null ? '' : '@${it.username}');
          final image = it.imageUrl;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: (image != null && image.isNotEmpty)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: AppImage(
                      path: image,
                      width: 48,
                      height: 48,
                      borderRadius: 10,
                    ),
                  )
                : CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: Icon(icon, color: AppColors.primary),
                  ),
            title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: subtitle.isEmpty
                ? null
                : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onTap(it),
          );
        }),
      ],
    );
  }
}

class _UserRow extends ConsumerWidget {
  const _UserRow({required this.user});

  final SearchUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    final following = state.followingIds.contains(user.id);
    final blocked = state.blocked.containsKey(user.id);
    final initials = user.displayName.isNotEmpty
        ? user.displayName.trim()[0].toUpperCase()
        : '?';
    final avatar = user.avatarUrl;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      // Mở hồ sơ công khai theo slug (/users/kimdidau, /users/maya...).
      onTap: () {
        notifier.recordHistory(state.query);
        context.push('/users/${user.profileSlug}');
      },
      leading: (avatar != null && avatar.isNotEmpty)
          ? ClipOval(child: AppImage(path: avatar, width: 44, height: 44))
          : CircleAvatar(
              backgroundColor: AppColors.primary,
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
      title: Text(
        user.displayName,
        style: const TextStyle(fontWeight: FontWeight.w700),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        user.location.isEmpty
            ? '@${user.username}'
            : '@${user.username} · ${user.location}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: blocked
          ? TextButton(
              onPressed: () async {
                final err = await notifier.unblockUser(user);
                if (!context.mounted) return;
                showTopAppToast(
                  context,
                  err ?? 'Đã bỏ chặn @${user.username}.',
                );
              },
              child: const Text('Bỏ chặn'),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () async {
                    final msg = await notifier.toggleFollow(user);
                    if (!context.mounted) return;
                    if (msg != null) showTopAppToast(context, msg);
                  },
                  child: Text(following ? 'Đang theo dõi' : 'Theo dõi'),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v != 'block') return;
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (dCtx) => AlertDialog(
                        title: Text('Chặn @${user.username}?'),
                        content: const Text(
                          'Bạn sẽ không còn thấy bài đăng và hoạt động '
                          'của người này nữa.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dCtx).pop(false),
                            child: const Text('Hủy'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(dCtx).pop(true),
                            child: const Text('Chặn'),
                          ),
                        ],
                      ),
                    );
                    if (confirm != true || !context.mounted) return;
                    final err = await notifier.blockUser(user);
                    if (!context.mounted) return;
                    showTopAppToast(
                      context,
                      err ?? 'Đã chặn @${user.username}.',
                    );
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'block',
                      child: Text('Chặn người dùng'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
