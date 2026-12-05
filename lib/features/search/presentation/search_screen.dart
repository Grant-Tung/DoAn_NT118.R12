import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../../trips/application/public_trips_provider.dart';
import '../application/search_provider.dart';
import '../data/search_models.dart';

/// Tìm kiếm tổng (P1-15): địa điểm / bài đăng / người dùng / món ăn trong
/// một ô tìm kiếm, qua `GET /v1/api/search?q=` + `GET /users/search`.
/// Lịch sử tìm kiếm lưu local (SharedPreferences). Tìm user có nút
/// Theo dõi (endpoint `/following/{userId}`) và Chặn (`/users/blocks`).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  // 6 tab: "Chuyến đi" là tab thứ 6 (index 5).
  static const _filters = [
    'Tất cả',
    'Địa điểm',
    'Bài đăng',
    'Người dùng',
    'Món ăn',
    'Chuyến đi',
  ];

  /// Gộp dấu tiếng Việt về chữ không dấu để "hue" tìm được "Huế".
  static String _fold(String input) {
    const dia = {
      'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
      'đ': 'd',
      'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
      'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
      'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
      'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    };
    final buf = StringBuffer();
    for (final ch in input.toLowerCase().runes) {
      final c = String.fromCharCode(ch);
      buf.write(dia[c] ?? c);
    }
    return buf.toString();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _tripDateLabel(DateTime? start, DateTime? end) {
    String f(DateTime d) => '${d.day}/${d.month}/${d.year}';
    if (start == null && end == null) return '';
    if (start != null && end != null) return '${f(start)} – ${f(end)}';
    return f(start ?? end!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    final hasQuery = state.query.trim().isNotEmpty;
    final results = state.results;
    // Tab "Chuyến đi": kết quả server (GET /public/trips/search, nối ở
    // đợt sửa tổng 05/12/2026) lên trước, kết quả local từ các trip đã tải
    // làm fallback khi server chưa trả.
    final serverTrips = ref.watch(publicTripsProvider);
    final serverTripResults = serverTrips.searchResults;
    final localTripIds =
        ref.watch(tripListProvider).map((t) => t.id).toSet();
    final List<Trip> localTrips = hasQuery
        ? ref
              .watch(tripListProvider)
              .where(
                (t) =>
                    _fold(t.title).contains(_fold(state.query.trim())) ||
                    _fold(
                      t.destinations.join(' '),
                    ).contains(_fold(state.query.trim())),
              )
              .toList()
        : const [];
    final showTrips =
        hasQuery &&
        (state.filter == 0 || state.filter == 5) &&
        (localTrips.isNotEmpty || serverTripResults.isNotEmpty);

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
            hintText: 'Tìm địa điểm, chuyến đi, bài đăng, người dùng…',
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
                    // Mở tab "Chuyến đi" thì tìm server luôn (nếu có từ khóa).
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
            if (state.isLoading)
              const Center(child: CircularProgressIndicator())
            else if (state.error != null)
              // Hướng 3: lỗi tìm kiếm có nút thử lại (mẫu Feed) thay vì
              // chỉ 1 dòng chữ như trước đây.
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
            else if (results == null && !showTrips)
              const Center(child: Text('Đang tìm…'))
            else if (!showTrips &&
                (state.filter == 5 ||
                    (results != null && results.isEmpty)))
              AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'Không tìm thấy kết quả nào',
                subtitle: 'Thử từ khóa khác hoặc đổi bộ lọc bên trên.',
                actionLabel: 'Xóa tìm kiếm',
                onAction: () {
                  _ctrl.clear();
                  notifier.setQuery('');
                },
              )
            else ...[
              if (showTrips) ...[
                const _GroupLabel('Chuyến đi'),
                ...serverTripResults.map((trip) {
                  final dateLabel =
                      _tripDateLabel(trip.startDate, trip.endDate);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.route_outlined),
                    title: Text(trip.title),
                    subtitle: Text(
                      dateLabel.isNotEmpty
                          ? dateLabel
                          : trip.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      // Màn chi tiết trip công khai đã có dữ liệu thật
                      // (GET /public/trips/{id}) nên mở thẳng; trip chỉ có
                      // trên máy (local) thì mở màn chi tiết trip của mình.
                      if (localTripIds.contains(trip.id)) {
                        context.push('/trips/${trip.id}');
                      } else {
                        context.push('/shared-trip/${trip.id}');
                      }
                    },
                  );
                }),
                // Chỉ ghi chú "local tạm thời" khi đúng là fallback
                // local, tức server chưa trả kết quả nào.
                if (localTrips.isNotEmpty && serverTripResults.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Kết quả local tạm thời — chỉ tìm trong các chuyến đi đã tải trên máy.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  ...localTrips.map(
                    (trip) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.route_outlined),
                      title: Text(trip.title),
                      subtitle: Text(
                        '${trip.dateRangeLabel} · ${trip.destinations.join(', ')}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/trips/${trip.id}'),
                    ),
                  ),
                ],
              ],
              if ((state.filter == 0 || state.filter == 1) &&
                  (results?.places.isNotEmpty ?? false))
                _ResultGroup(
                  title: 'Địa điểm',
                  items: results?.places ?? const <SearchResultItem>[],
                  icon: Icons.place_outlined,
                  onTap: (id) => context.push('/place/$id'),
                ),
              if ((state.filter == 0 || state.filter == 2) &&
                  (results?.posts.isNotEmpty ?? false))
                _ResultGroup(
                  title: 'Bài đăng',
                  items: results?.posts ?? const <SearchResultItem>[],
                  icon: Icons.article_outlined,
                  onTap: (id) => context.push('/home/post/$id'),
                ),
              if ((state.filter == 0 || state.filter == 3) &&
                  state.users.isNotEmpty)
                ...[
                  const _GroupLabel('Người dùng'),
                  ...state.users.map((u) => _UserRow(user: u)),
                ],
              if ((state.filter == 0 || state.filter == 4) &&
                  (results?.foods.isNotEmpty ?? false))
                _ResultGroup(
                  title: 'Món ăn',
                  items: results?.foods ?? const <SearchResultItem>[],
                  icon: Icons.restaurant_outlined,
                  // Hướng 3: trước đây bấm vào món ăn không làm gì
                  // (`onTap: (_) {}`) dù đã có route `/food/:id`.
                  onTap: (id) => context.push('/food/$id'),
                ),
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
                children: state.history
                    .map(
                      (h) => ActionChip(
                        label: Text(h),
                        onPressed: () {
                          _ctrl.text = h;
                          notifier.setQuery(h);
                          notifier.submitQuery(h);
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
            ],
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
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupLabel(title),
        ...items.map(
          (it) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon),
            title: Text(it.name),
            subtitle: it.username == null ? null : Text('@${it.username}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => onTap(it.id),
          ),
        ),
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

    return ListTile(
      contentPadding: EdgeInsets.zero,
      // Hướng 3: bấm vào người dùng thì mở hồ sơ công khai `/users/:id`
      // — route này trước đây chỉ tới được bằng deep link.
      onTap: () => context.push('/users/${user.id}'),
      leading: CircleAvatar(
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
      ),
      subtitle: Text('@${user.username}'),
      trailing: blocked
          ? TextButton(
              onPressed: () async {
                final err = await notifier.unblockUser(user);
                if (!context.mounted) return;
                showTopAppToast(context, err ?? 'Đã bỏ chặn @${user.username}.');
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
