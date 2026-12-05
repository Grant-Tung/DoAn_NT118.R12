import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../auth/application/auth_provider.dart';
import '../../explore/application/explore_provider.dart';
import '../../feed/presentation/feed_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _sectionIndex = 0; // 0: Khám phá, 1: Bảng tin (Feed)
  final _searchCtrl = TextEditingController();

  static const _cities = ['Hà Nội', 'Đà Lạt', 'Huế', 'Tất cả'];

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final explore = ref.watch(exploreProvider);
    final name = auth.user?.displayName ?? 'Bạn';

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(exploreProvider.notifier).load(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_greeting()}, $name',
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Lên kế hoạch, khám phá và tìm những chuyến đi để đời',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          showTopAppToast(context, 'Chưa có thông báo mới'),
                      icon: const Icon(LucideIcons.bell),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) =>
                            ref.read(exploreProvider.notifier).setSearchQuery(v),
                        decoration: const InputDecoration(
                          hintText: 'Tìm địa điểm',
                          prefixIcon: Icon(LucideIcons.search, size: 18),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      initialValue: explore.selectedCity,
                      onSelected: (city) =>
                          ref.read(exploreProvider.notifier).selectCity(city),
                      itemBuilder: (_) => _cities
                          .map((c) => PopupMenuItem(value: c, child: Text(c)))
                          .toList(),
                      child: Chip(
                        avatar: const Icon(
                          LucideIcons.map_pin,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        label: Text(
                          explore.selectedCity,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/trips'),
                        icon: const Icon(LucideIcons.briefcase, size: 15),
                        label: const Text('Chuyến đi', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/tracker'),
                        icon: const Icon(LucideIcons.navigation, size: 15),
                        label: const Text('Tracker', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/quests'),
                        icon: const Icon(LucideIcons.trophy, size: 15),
                        label: const Text('Quest', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(LucideIcons.compass, size: 16),
                      label: Text('Khám phá'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(LucideIcons.flame, size: 16),
                      label: Text('Bảng tin'),
                    ),
                  ],
                  selected: {_sectionIndex},
                  onSelectionChanged: (s) =>
                      setState(() => _sectionIndex = s.first),
                ),
              ),
              const SizedBox(height: 16),
              if (_sectionIndex == 1)
                const FeedSection()
              else ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Khuya rồi, ăn gì đây?',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    children: [
                      ActionChip(
                        avatar: const Icon(LucideIcons.moon, size: 14),
                        label: const Text('Ăn đêm'),
                        onPressed: () => ref
                            .read(exploreProvider.notifier)
                            .setSearchQuery('Lẩu'),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(LucideIcons.coffee, size: 14),
                        label: const Text('Đi uống'),
                        onPressed: () => ref
                            .read(exploreProvider.notifier)
                            .setSearchQuery('Đồ uống'),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(LucideIcons.sparkles, size: 14),
                        label: const Text('Hỏi Pengoo'),
                        onPressed: () => context.go('/chat'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Điểm đến quanh ${explore.selectedCity}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 220,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: explore.places.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final p = explore.places[i];
                      return GestureDetector(
                        onTap: () => context.push('/place/${p.id}'),
                        child: SizedBox(
                          width: 195,
                          child: Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  height: 98,
                                  color: p.accentColor.withValues(alpha: 0.2),
                                  padding: const EdgeInsets.all(8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Chip(
                                        label: Text(
                                          p.category,
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      IconButton(
                                        onPressed: () {
                                          ref
                                              .read(exploreProvider.notifier)
                                              .toggleSavePlace(p.id);
                                          showTopAppToast(
                                            context,
                                            p.isSaved
                                                ? 'Đã bỏ lưu'
                                                : 'Đã lưu địa điểm',
                                          );
                                        },
                                        icon: Icon(
                                          p.isSaved
                                              ? Icons.bookmark
                                              : Icons.bookmark_border,
                                          color: p.isSaved
                                              ? AppColors.accentPink
                                              : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            size: 15,
                                            color: Color(0xFFF59E0B),
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${p.rating} (${p.reviewCount})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        p.address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Đặc sản ${explore.selectedCity} có gì ngon?',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ...explore.foods.map(
                  (f) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Card(
                      child: ListTile(
                        onTap: () => context.push('/food/${f.id}'),
                        leading: CircleAvatar(
                          backgroundColor: f.accentColor.withValues(alpha: 0.16),
                          child: Icon(
                            LucideIcons.utensils,
                            color: f.accentColor,
                            size: 18,
                          ),
                        ),
                        title: Text(
                          f.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(f.placeName),
                        trailing: Text(
                          '${f.rating} ★',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hoạt động quanh ${explore.selectedCity}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.map, size: 14),
                        label: const Text('Bản đồ'),
                        onPressed: () => context.go('/map'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    child: ListTile(
                      onTap: () => context.push('/marketplace'),
                      leading: const Icon(
                        LucideIcons.compass,
                        color: AppColors.accentPink,
                      ),
                      title: Text('Tour & trải nghiệm tại ${explore.selectedCity}'),
                      subtitle: const Text('Xem gợi ý hoạt động & đặt chỗ'),
                      trailing: const Icon(LucideIcons.chevron_right),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
