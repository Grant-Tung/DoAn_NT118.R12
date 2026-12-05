import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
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
  static const _filters = ['Tất cả', 'Địa điểm', 'Bài đăng', 'Người dùng', 'Món ăn'];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    final hasQuery = state.query.trim().isNotEmpty;
    final results = state.results;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: notifier.setQuery,
          onSubmitted: (v) => notifier.submitQuery(v),
          decoration: InputDecoration(
            hintText: 'Tìm địa điểm, bài đăng, người dùng…',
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
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(
                  _filters.length,
                  (i) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppFilterChip(
                      label: _filters[i],
                      selected: state.filter == i,
                      onTap: () => notifier.setFilter(i),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (state.isLoading)
              const Center(child: CircularProgressIndicator())
            else if (state.error != null)
              Center(child: Text(state.error!))
            else if (results == null)
              const Center(child: Text('Đang tìm…'))
            else if (results.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Không tìm thấy kết quả nào.')),
              )
            else ...[
              if ((state.filter == 0 || state.filter == 1) &&
                  results.places.isNotEmpty)
                _ResultGroup(
                  title: 'Địa điểm',
                  items: results.places,
                  icon: Icons.place_outlined,
                  onTap: (id) => context.push('/place/$id'),
                ),
              if ((state.filter == 0 || state.filter == 2) &&
                  results.posts.isNotEmpty)
                _ResultGroup(
                  title: 'Bài đăng',
                  items: results.posts,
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
                  results.foods.isNotEmpty)
                _ResultGroup(
                  title: 'Món ăn',
                  items: results.foods,
                  icon: Icons.restaurant_outlined,
                  onTap: (_) {},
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
