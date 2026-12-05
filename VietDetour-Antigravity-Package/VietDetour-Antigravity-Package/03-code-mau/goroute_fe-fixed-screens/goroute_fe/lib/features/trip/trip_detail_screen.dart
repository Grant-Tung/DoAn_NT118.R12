import 'package:flutter/material.dart';
import '../../core/mock/mock_data.dart';
import '../../core/mock/mock_models.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/segmented_toggle.dart';
import '../../shared/widgets/toast.dart';

/// Shared trip detail (phone_04 / 05 / 06) — a scrolling page, NO tabs.
/// Route /home/trip (inside the shell; the floating bottom nav is drawn
/// by the shell, so the comment bar is pinned above it and the scroll
/// content ends with ~170px bottom padding).
/// Audit fix: no "Tổng quan" tab, no "Ngân sách" tab — the budget card
/// lives at the top of the "Câu chuyện" view, and the category chips +
/// like/comment/use/view stats belong to this shared view.
class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({super.key});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _collapsed = false;
  int _mode = 0; // 0 = Câu chuyện, 1 = Lịch trình gọn

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      final collapsed = _scrollController.offset > 200;
      if (collapsed != _collapsed) {
        setState(() => _collapsed = collapsed);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBlue,
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: Colors.white,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                actions: [
                  CircleIconButton(
                    icon: Icons.share_outlined,
                    onTap: () {},
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(
                    icon: Icons.more_horiz,
                    onTap: () {},
                  ),
                  const SizedBox(width: 12),
                ],
                title: _collapsed
                    ? const Text(
                        'Huế 3N2D 2026',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      )
                    : null,
                flexibleSpace: FlexibleSpaceBar(
                  background: Image.asset(
                    '${MockData.img}/hue_aerial.jpg',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              // White ticket card, overlapping the hero bottom.
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: _TicketCard(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _StatsRow(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _ActionButtons(),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(
                    'chuyến đi team building vui vẻ',
                    style: TextStyle(fontSize: 16, color: AppColors.ink),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '27 ĐIỂM ĐẾN',
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.5,
                          color: AppColors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _CategoryChips(),
                    ],
                  ),
                ),
              ),
              // Story mode only: budget card sits above the toggle (phone_05).
              if (_mode == 0)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _BudgetCard(),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: SegmentedToggle(
                    options: const ['Câu chuyện', 'Lịch trình gọn'],
                    selectedIndex: _mode,
                    onSelected: (i) => setState(() => _mode = i),
                  ),
                ),
              ),
              if (_mode == 0)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _StoryView(),
                  ),
                )
              else
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _CompactView(),
                  ),
                ),
              // Room for the pinned comment bar + the shell's floating nav.
              const SliverToBoxAdapter(child: SizedBox(height: 170)),
            ],
          ),
          // Pinned comment bar, above the shell's floating bottom nav.
          Positioned(
            left: 16,
            right: 16,
            bottom: 92,
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primary,
                    child: Icon(Icons.person, size: 22, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Viết bình luận...',
                        hintStyle: TextStyle(color: AppColors.muted),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.send, color: AppColors.ink),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White ticket card overlapping the hero (phone_04).
class _TicketCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on_outlined, size: 16, color: AppColors.grey),
              SizedBox(width: 4),
              Text(
                'HUẾ',
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                  color: AppColors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            MockData.tripTitle,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            MockData.tripDates,
            style: const TextStyle(fontSize: 14, color: AppColors.grey),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatCell(label: 'NGÀY', value: '${MockData.tripDays}'),
              _StatCell(label: 'ĐIỂM', value: '${MockData.tripStops}'),
              _StatCell(label: 'NGƯỜI', value: '${MockData.tripPeople}'),
              _StatCell(
                label: 'MỖI NGƯỜI',
                value: MockData.tripPerPerson,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _DashedDivider(),
          const SizedBox(height: 12),
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primary,
                child: Text(
                  'k',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      MockData.tripAuthor,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      MockData.tripAuthorNote,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  'Theo dõi',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              color: AppColors.grey,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 10).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(
              width: 5,
              height: 1,
              color: Colors.grey.shade300,
            ),
          ),
        );
      },
    );
  }
}

/// ♡ 19 · 💬 5 · 17 lượt dùng · 2036 lượt xem (phone_04).
class _StatsRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 13, color: AppColors.grey);
    return Row(
      children: [
        const Icon(Icons.favorite_border, size: 20, color: AppColors.grey),
        const SizedBox(width: 4),
        Text('${MockData.tripLikes}', style: style),
        const SizedBox(width: 10),
        const Icon(Icons.chat_bubble_outline, size: 20, color: AppColors.grey),
        const SizedBox(width: 4),
        Text('${MockData.tripComments}', style: style),
        const Spacer(),
        const Icon(Icons.copy, size: 18, color: AppColors.grey),
        const SizedBox(width: 4),
        Text('${MockData.tripUses} lượt dùng', style: style),
        const SizedBox(width: 10),
        const Icon(Icons.visibility_outlined, size: 20, color: AppColors.grey),
        const SizedBox(width: 4),
        Text('${MockData.tripViews} lượt xem', style: style),
      ],
    );
  }
}

/// Video / Map (white pills) + Copy (pink pill) — phone_04.
class _ActionButtons extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _WhitePillButton(
          icon: Icons.play_circle_outline,
          label: 'Video',
          onTap: () {},
        ),
        const SizedBox(width: 8),
        _WhitePillButton(
          icon: Icons.map_outlined,
          label: 'Map',
          onTap: () {},
        ),
        const SizedBox(width: 8),
        _WhitePillButton(
          icon: Icons.copy,
          label: 'Copy',
          pink: true,
          onTap: () => showAddedToast(context, message: 'Đã sao chép'),
        ),
      ],
    );
  }
}

class _WhitePillButton extends StatelessWidget {
  const _WhitePillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.pink = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool pink;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: pink ? AppColors.accent : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: pink ? null : Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: pink ? Colors.white : AppColors.ink),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: pink ? Colors.white : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "27 ĐIỂM ĐẾN" category chips (phone_04).
/// NOTE: 8 chips are visible on the photo (the 6th, bus icon, has its
/// label cut off at the right edge) — MockData.tripStopCategories has
/// all 8 and sums to 27, so all 8 are shown.
class _CategoryChips extends StatelessWidget {
  static const Map<String, IconData> _icons = {
    'Nhà hàng': Icons.restaurant,
    'Điểm tham quan': Icons.account_balance,
    'Tâm linh': Icons.temple_buddhist,
    'Thiên nhiên': Icons.park,
    'Mua sắm': Icons.shopping_bag,
    'Phương tiện': Icons.directions_bus,
    'Khách sạn': Icons.bed,
    'Giải trí': Icons.celebration,
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: MockData.tripStopCategories.entries.map((entry) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _icons[entry.key] ?? Icons.place_outlined,
                size: 18,
                color: AppColors.body,
              ),
              const SizedBox(width: 6),
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.ink,
                    fontFamily: 'BeVietnamPro',
                  ),
                  children: [
                    TextSpan(
                      text: '${entry.value} ',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: entry.key),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Budget card (phone_05): total + per-person, 2×2 category split.
/// Shown at the top of the "Câu chuyện" view only (audit §2).
class _BudgetCard extends StatelessWidget {
  const _BudgetCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.grey,
                fontFamily: 'BeVietnamPro',
              ),
              children: [
                TextSpan(
                  text: '${MockData.budgetTotal} ',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                TextSpan(text: 'tổng · ${MockData.budgetPerPerson}'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _BudgetRow(entry: MockData.budgetSplit[0]),
                    const SizedBox(height: 10),
                    _BudgetRow(entry: MockData.budgetSplit[2]),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _BudgetRow(entry: MockData.budgetSplit[1]),
                    const SizedBox(height: 10),
                    _BudgetRow(entry: MockData.budgetSplit[3]),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({required this.entry});
  final (String, String, Color) entry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: entry.$3,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            entry.$1,
            style: const TextStyle(fontSize: 14, color: AppColors.ink),
          ),
        ),
        Text(
          entry.$2,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// "Câu chuyện" view (phone_05): day header + DAY 01 stamp + story cards.
class _StoryView extends StatelessWidget {
  const _StoryView();

  // Placeholder photos for the first 2 stops (no per-stop image in MockData).
  static const List<String> _storyImages = [
    '${MockData.img}/hue_aerial.jpg',
    '${MockData.img}/street_food.jpg',
  ];

  @override
  Widget build(BuildContext context) {
    final stops = MockData.day1Stops.take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    MockData.day1Label,
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.5,
                      color: AppColors.grey,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ngày 1',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    MockData.day1Meta,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.grey,
                    ),
                  ),
                ],
              ),
            ),
            // "DAY 01" stamp, rotated -12°.
            Transform.rotate(
              angle: -0.21,
              child: Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary, width: 2),
                ),
                child: const Text(
                  'DAY\n01',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _StoryCard(stop: stops[0], image: _storyImages[0]),
        const _DottedConnector(),
        _StoryCard(stop: stops[1], image: _storyImages[1]),
      ],
    );
  }
}

/// Polaroid-style story card: photo + orange time badge + title +
/// subtitle + price chip (phone_05).
class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.stop, required this.image});
  final TripStop stop;
  final String image;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  image,
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: -12,
                right: -6,
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8590C),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text(
                    stop.time,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            stop.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          // MockData has no per-stop note ("công ty tài trợ" on the photo),
          // so the address is shown as the subtitle line.
          Text(
            stop.address,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: AppColors.grey),
          ),
          if (stop.price != null) ...[
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 15,
                    color: AppColors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    stop.price!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Vertical dotted connector between story cards (phone_05).
class _DottedConnector extends StatelessWidget {
  const _DottedConnector();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: List.generate(
            5,
            (_) => Container(
              width: 4,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 3),
              decoration: const BoxDecoration(
                color: Color(0xFF9CA3AF),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Lịch trình gọn" view (phone_06): day header + timeline rows.
class _CompactView extends StatelessWidget {
  const _CompactView();

  static const Map<String, IconData> _categoryIcons = {
    'transport': Icons.directions_bus,
    'food': Icons.restaurant,
    'landmark': Icons.account_balance,
    'temple': Icons.temple_buddhist,
    'stay': Icons.bed,
  };

  static const Map<String, Color> _categoryColors = {
    'transport': AppColors.catTransport,
    'food': AppColors.catFood,
    'landmark': Color(0xFFF59E0B),
    'temple': Color(0xFF8D6E63),
    'stay': AppColors.catStay,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              MockData.day1Label,
              style: const TextStyle(
                fontSize: 12,
                letterSpacing: 1.5,
                color: AppColors.grey,
              ),
            ),
            const Spacer(),
            Text(
              MockData.day1Total,
              style: const TextStyle(
                fontSize: 14,
                letterSpacing: 1.5,
                color: AppColors.grey,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...MockData.day1Stops.map((stop) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    stop.time,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Icon(
                  _categoryIcons[stop.category] ?? Icons.place_outlined,
                  size: 20,
                  color: _categoryColors[stop.category] ?? AppColors.grey,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stop.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                if (stop.price != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 2),
                    child: Text(
                      stop.price!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.grey,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => showAddedToast(context),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.grey),
                    ),
                    child: const Icon(Icons.add, size: 16, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
