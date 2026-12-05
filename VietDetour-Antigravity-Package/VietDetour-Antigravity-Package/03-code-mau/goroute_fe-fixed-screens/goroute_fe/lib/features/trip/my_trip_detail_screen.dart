import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/mock/mock_data.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/pengoo_avatar.dart';
import '../../shared/widgets/segmented_toggle.dart';
import '../../shared/widgets/star_rating.dart';
import '../../shared/widgets/toast.dart';

/// Owned trip detail (phone_19) — exactly 4 tabs:
/// Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú (audit §1).
/// Route /my-trip (top-level, covers the shell — no bottom nav here,
/// so the pink + FAB sits at the standard bottom-right position).
/// Only the "Lịch trình" tab has full content; the other three show a
/// simple empty state (brief-D).
class MyTripDetailScreen extends StatefulWidget {
  const MyTripDetailScreen({super.key});

  @override
  State<MyTripDetailScreen> createState() => _MyTripDetailScreenState();
}

class _MyTripDetailScreenState extends State<MyTripDetailScreen> {
  int _tab = 0;
  int _day = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBlue,
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddedToast(context, message: 'Thêm hoạt động'),
        backgroundColor: AppColors.accent,
        // M3 default FAB is a rounded square; the real app (phone_19)
        // has a pink CIRCLE + button.
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Hero(
              tab: _tab,
              onTabSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 40),
            if (_tab == 0) ...[
              // "Thêm mô tả" (mock affordance).
              GestureDetector(
                onTap: () {},
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'Thêm mô tả',
                    style: TextStyle(fontSize: 15, color: AppColors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _DayChips(
                selected: _day,
                onSelected: (i) => setState(() => _day = i),
              ),
              const SizedBox(height: 8),
              _ScheduleEmptyState(day: _day + 1),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 24, 16, 4),
                child: Text(
                  'Mọi người hay đến',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Được thêm vào chuyến đi và check-in nhiều nhất quanh đây',
                  style: TextStyle(fontSize: 13, color: AppColors.grey),
                ),
              ),
              const SizedBox(height: 12),
              _NearbyPopularRow(),
            ] else
              const _SimpleEmptyState(),
            // Room for the pink + FAB.
            const SizedBox(height: 110),
          ],
        ),
      ),
    );
  }
}

/// Cover photo (sunset lake) + title + meta + 4-tab bar overlapping
/// the cover bottom (phone_19).
class _Hero extends StatelessWidget {
  const _Hero({required this.tab, required this.onTabSelected});
  final int tab;
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Image.asset(
          '${MockData.img}/lake.jpg',
          width: double.infinity,
          height: 300,
          fit: BoxFit.cover,
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black54],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  CircleIconButton(
                    icon: Icons.more_vert,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 64,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                MockData.myTripTitle,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    MockData.myTripDates,
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.people_outline,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${MockData.myTripPeople}',
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${MockData.myTripActivities} hoạt động',
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Dark translucent tab bar, overlapping the cover bottom.
        Positioned(
          left: 16,
          right: 16,
          bottom: -24,
          child: Container(
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.45),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: List.generate(MockData.myTripTabs.length, (i) {
                final selected = i == tab;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => onTabSelected(i),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            selected ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        MockData.myTripTabs[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}

/// Day chips (phone_19): first chip, then a ⋮ menu icon, then the rest.
/// Selected chip = white pill, bold; others = grey-blue pills.
class _DayChips extends StatelessWidget {
  const _DayChips({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    for (var i = 0; i < MockData.myTripDayChips.length; i++) {
      chips.add(_DayChip(
        label: MockData.myTripDayChips[i],
        selected: i == selected,
        onTap: () => onSelected(i),
      ));
      // The ⋮ menu icon sits right after the first chip on the photo.
      if (i == 0) {
        chips.add(const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Icon(Icons.more_vert, size: 20, color: AppColors.grey),
        ));
      }
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: chips),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Colors.white : const Color(0xFFDCE7F2),
          borderRadius: BorderRadius.circular(18),
          boxShadow: selected ? AppColors.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.ink : AppColors.grey,
          ),
        ),
      ),
    );
  }
}

/// Empty state for the "Lịch trình" tab (phone_19).
class _ScheduleEmptyState extends StatelessWidget {
  const _ScheduleEmptyState({required this.day});
  final int day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Column(
          children: [
            const PengooAvatar(size: 90),
            const SizedBox(height: 12),
            Text(
              'Thêm hoạt động vào ngày $day',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Nhấn để chọn mục muốn thêm',
              style: TextStyle(fontSize: 14, color: AppColors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

/// Simple empty state for the Chi tiêu / Kỷ niệm / Ghi chú tabs
/// (no real content photographed for these tabs).
class _SimpleEmptyState extends StatelessWidget {
  const _SimpleEmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            PengooAvatar(size: 90),
            SizedBox(height: 12),
            Text(
              'Chưa có nội dung',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Mọi người hay đến" horizontal cards (phone_19).
/// Tapping a card goes to /place; the + button shows the "Đã thêm" toast.
class _NearbyPopularRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 246,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: MockData.nearbyPopular.length,
        itemBuilder: (context, index) {
          final place = MockData.nearbyPopular[index];
          return GestureDetector(
            onTap: () => context.go('/place'),
            child: Container(
              width: 200,
              margin: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          place.image,
                          width: 200,
                          height: 130,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => showAddedToast(context),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.add,
                              size: 20,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      RatingText(
                        rating: place.rating,
                        count: place.reviewCount,
                        size: 13,
                      ),
                      Text(
                        ' · ${place.distance}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.grey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
