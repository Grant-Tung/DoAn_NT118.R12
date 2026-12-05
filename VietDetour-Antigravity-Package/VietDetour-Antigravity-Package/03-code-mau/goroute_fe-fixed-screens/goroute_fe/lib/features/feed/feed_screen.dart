import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/mock_data.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/filter_chip.dart';
import '../../shared/widgets/post_card.dart';
import '../../shared/widgets/segmented_toggle.dart';
import '../../shared/widgets/toast.dart';
import '../friends/friends_tab.dart';

/// Feed (tab Home) — phone_01 / 03 / 07.
///
/// Audit fixes applied here (see antigravity-audit.md §8, §14):
/// - NO "đăng bài" / "Viết bài" / "+" button anywhere in the Feed.
///   Posting goes through the "Viết bài" button on Profile (phone_16).
/// - NO weather card, NO City Stories at the top of the Feed — neither
///   appears in any real Feed screenshot (phone_01 / 03 / 07).
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  int _tabIndex = 0; // 0 = Dành cho bạn, 1 = Bạn bè
  // -1 = no filter selected: on the real Feed (phone_01) no chip is pink.
  int _filterIndex = -1;

  static const List<IconData> _filterIcons = [
    Icons.route, // Chuyến đi
    Icons.restaurant, // Nhà hàng
    Icons.local_drink, // Đồ uống
    Icons.account_balance, // Tham quan
    Icons.bed, // Lưu trú
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBlue,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            const SizedBox(height: 12),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  // Feed tab has its own chip row (phone_01: leading
                  // paper-plane chip, no chip selected); the Friends tab
                  // renders its own row (phone_08: "Chuyến đi" pink).
                  Column(
                    children: [
                      FilterChipRow(
                        labels: MockData.feedFilters,
                        icons: _filterIcons,
                        selectedIndex: _filterIndex,
                        onSelected: (i) => setState(() => _filterIndex = i),
                        leadingIcon: Icons.send,
                        onLeadingTap: () {},
                      ),
                      const SizedBox(height: 16),
                      Expanded(child: _buildFeedList()),
                    ],
                  ),
                  const FriendsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                _TopTab(
                  label: 'Dành cho bạn',
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                const SizedBox(width: 20),
                _TopTab(
                  label: 'Bạn bè',
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
              ],
            ),
          ),
          CircleIconButton(icon: Icons.search, onTap: () {}),
          const SizedBox(width: 10),
          CircleIconButton(
            icon: Icons.notifications_outlined,
            onTap: () => context.go('/notifications'),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
      itemCount: MockData.feedPosts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 28),
      itemBuilder: (_, i) {
        final post = MockData.feedPosts[i];
        return PostCard(
          post: post,
          // Tap on the photo / place -> post detail.
          onTap: () => context.go('/home/post'),
          // Tap on a shared-trip ticket card -> shared trip detail.
          onTripTap: () => context.go('/home/trip'),
          // Tap the bookmark icon -> "Đã thêm" toast (phone_07).
          onBookmark: () => showAddedToast(context),
        );
      },
    );
  }
}

/// Top tab ("Dành cho bạn" / "Bạn bè"): bold + black underline when
/// selected, grey plain text when not — as in phone_01.
class _TopTab extends StatelessWidget {
  const _TopTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? AppColors.ink : AppColors.grey,
          ),
        ),
      ),
    );
  }
}
