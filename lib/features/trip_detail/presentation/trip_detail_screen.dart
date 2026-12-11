import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../chat/application/chat_provider.dart';
import '../../memories/presentation/memories_screen.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';
import 'stop_photo.dart';
import 'trip_members_sheet.dart';

/// Hash ổn định theo chuỗi (dùng để xoay vòng ảnh fallback theo id,
/// không dùng Random để cùng một trip luôn hiện cùng một ảnh).
int _stableHash(String value) {
  var hash = 0;
  for (final unit in value.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}

/// Ảnh bìa trip: ưu tiên `coverImage` từ backend (agent backend đang bổ
/// sung field này — hiện backend trả rỗng nên mock/server đều rơi về đây).
/// Khi `coverImage` rỗng thì fallback bằng ẢNH THẬT theo điểm đến, xoay
/// vòng theo id trip (không dùng placeholder, không để mọi trip cùng một
/// ảnh hồ như trước).
String _coverImageForTrip(Trip trip) {
  if (trip.coverImage.isNotEmpty) return trip.coverImage;
  final haystack =
      '${trip.title} ${trip.destinations.join(' ')}'.toLowerCase();
  const byDestination = <String, List<String>>{
    'huế': [AppImages.hueCitadel, AppImages.hueTemple],
    'hue': [AppImages.hueCitadel, AppImages.hueTemple],
    'hội an': [AppImages.hoiAnLanterns, AppImages.hoiAnTown],
    'hoi an': [AppImages.hoiAnLanterns, AppImages.hoiAnTown],
    'hạ long': [AppImages.halong, AppImages.halongKayak],
    'ha long': [AppImages.halong, AppImages.halongKayak],
    'đà nẵng': [AppImages.daNangBeach, AppImages.goldenBridge],
    'da nang': [AppImages.daNangBeach, AppImages.goldenBridge],
    'sa pa': [AppImages.saPaTerraces, AppImages.mountainClouds],
    'sapa': [AppImages.saPaTerraces, AppImages.mountainClouds],
    'hà giang': [AppImages.haGiang, AppImages.mountainClouds],
    'ha giang': [AppImages.haGiang, AppImages.mountainClouds],
    'ninh bình': [AppImages.ninhBinh, AppImages.banGioc],
    'ninh binh': [AppImages.ninhBinh, AppImages.banGioc],
    'hà nội': [AppImages.hanoiLake, AppImages.hanoiCathedral, AppImages.hanoiOld],
    'ha noi': [AppImages.hanoiLake, AppImages.hanoiCathedral, AppImages.hanoiOld],
    'hồ': [AppImages.hanoiLake, AppImages.hanoiCathedral],
  };
  for (final entry in byDestination.entries) {
    if (haystack.contains(entry.key)) {
      return entry.value[_stableHash(trip.id) % entry.value.length];
    }
  }
  const pool = [
    AppImages.hanoiLake,
    AppImages.hueCitadel,
    AppImages.hoiAnLanterns,
    AppImages.halong,
    AppImages.saPaTerraces,
    AppImages.daNangBeach,
  ];
  return pool[_stableHash(trip.id) % pool.length];
}

/// Ảnh có sẵn cho một hoạt động trong chế độ Câu chuyện: dùng chung
/// [photoForStop] với màn trip được chia sẻ (xem `stop_photo.dart`)
/// khớp từ khóa theo tên hoạt động + category thay vì xoay mù theo
/// hash như trước (dữ liệu server đặt category 'Tham quan' cho mọi
/// hoạt động nên sân bay/Meliá đều nhận ảnh sai).
String _storyPhotoFor(TripActivity activity, int index) =>
    photoForStop(activity.title, index, category: activity.category);

/// Chi tiết trip của chính mình — ĐÚNG 4 tab:
/// Lịch trình / Chi tiêu / Kỷ niệm / Ghi chú.
class TripDetailScreen extends ConsumerStatefulWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  /// Nhãn 4 tab theo locale: 'Lịch trình / Chi tiêu / Kỷ niệm /
  /// Ghi chú' ở vi, dài hơn ở en/de — pill tab đã dùng Expanded + text
  /// co theo pill nên không tràn (kiểm chứng ở test detail_screens_i18n).
  List<String> _tabsFor(BuildContext context) => [
        AppStrings.of(context, 'tabItinerary'),
        AppStrings.of(context, 'tabExpenses'),
        AppStrings.of(context, 'tabMemories'),
        AppStrings.of(context, 'tabNotes'),
      ];
  static const _nearbyPopular = [
    (
      'p_hanoi_1',
      'Hoan Kiem Lake',
      4.7,
      '12.641',
      '193 m',
      'Hoan Kiem, Ha Noi, Vietnam',
      AppImages.hanoiLake,
    ),
    (
      'p_hanoi_2',
      "St. Joseph's Cathedral",
      4.6,
      '7.586',
      '554 m',
      '1 P. Nhà Thờ, Phường, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      AppImages.hanoiCathedral,
    ),
  ];

  int _tab = 0;
  int _mode = 0; // 0 = Câu chuyện, 1 = Lịch trình gọn
  int _selectedDay = 1;
  final _noteCtrl = TextEditingController();

  /// Chỉ số các địa điểm "Mọi người hay đến" đã thêm vào chuyến này
  /// (nút ⊕ của địa điểm đó biến mất sau khi thêm — như ảnh có sẵn
  /// ở Shared trip).
  final _addedPopular = <int>{};

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripListProvider);
    // danh sách trip tải async — đang tải thì hiện spinner chứ
    // không báo "không tìm thấy" giả; tải lỗi thì báo lỗi + thử lại.
    final tripsLoading = ref.watch(tripListLoadingProvider);
    final tripsError = ref.watch(tripListErrorProvider);
    // Deep link id lạ (vd UUID cũ trước reset DB) KHÔNG được fallback sang
    // trip đầu tiên — phải báo rõ không tìm thấy (màn lỗi dưới). Trước đây
    // `orElse` trả `trips.first` nên link cũ mở nhầm trip Hà Nội.
    final trip = trips.cast<Trip?>().firstWhere(
      (t) => t?.id == widget.tripId,
      orElse: () => null,
    );

    if (trip == null && tripsLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.of(context, 'tripDetailTitle'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (trip == null && tripsError != null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.of(context, 'tripDetailTitle'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppStrings.of(context, 'tripLoadError')),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.read(tripListProvider.notifier).load(),
                  child: Text(AppStrings.of(context, 'retry')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (trip == null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppStrings.of(context, 'tripDetailTitle'))),
        body: Center(child: Text(AppStrings.of(context, 'tripNotFound'))),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_tab == 1) {
            context.push('/budget/add?tripId=${trip.id}');
            return;
          }
          ref
              .read(tripListProvider.notifier)
              .addActivity(
                trip.id,
                TripActivity(
                  id: 'a_${DateTime.now().millisecondsSinceEpoch}',
                  dayIndex: _selectedDay,
                  time: '19:30',
                  title: 'Dạo phố & thưởng thức đặc sản',
                  category: 'Nhà hàng',
                  costVnd: 150000,
                ),
              );
          showTopAppToast(context, 'Đã thêm');
        },
        backgroundColor: AppColors.accentPink,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      // Chip chọn ngày (tab Lịch trình) là SliverPersistentHeader ghim:
      // khi cuộn, hàng chip dừng ngay dưới status bar (có đệm trên bằng
      // chiều cao status bar + nền đặc) thay vì trượt lên dính sát
      // status bar như trước (màn này không có AppBar, body cũ là
      // SingleChildScrollView nên chip trôi tuột lên mép trên).
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _HeroHeader(
              trip: trip,
              tab: _tab,
              tabs: _tabsFor(context),
              onTabSelected: (i) => setState(() => _tab = i),
              onMembersTap: () => showTripMembersSheet(context, ref, trip),
              onChatTap: () async {
                // Phòng chat riêng của chuyến này (gắn tripId): dựng
                // phòng nếu chưa có trong danh sách Chat rồi mở đúng
                // phòng đó.
                final id = await ref
                    .read(chatProvider.notifier)
                    .ensureTripChat(trip.id);
                if (!context.mounted) return;
                if (id == null) {
                  showTopAppToast(context, 'Không mở được chat của chuyến');
                  return;
                }
                context.push('/chat/$id');
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          if (_tab == 0) ...[
            SliverToBoxAdapter(
              child: _buildItineraryHead(context, trip),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _DayChipsHeaderDelegate(
                dayCount: trip.dayCount,
                selectedDay: _selectedDay,
                topPadding: MediaQuery.paddingOf(context).top,
                onSelected: (d) => setState(() => _selectedDay = d),
              ),
            ),
            SliverToBoxAdapter(
              child: _buildItineraryBody(context, trip),
            ),
          ],
          if (_tab == 1)
            SliverToBoxAdapter(child: _buildExpensesTab(context, trip)),
          if (_tab == 2) ..._buildMemoriesSlivers(context, trip),
          if (_tab == 3)
            SliverToBoxAdapter(child: _buildNotesTab(context, trip)),
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ],
      ),
    );
  }

  /// Đầu tab Lịch trình: toggle chế độ + bảng ngân sách (chế độ Câu chuyện).
  /// Hàng chip chọn ngày nằm riêng ở [_DayChipsHeaderDelegate] (ghim).
  Widget _buildItineraryHead(BuildContext context, Trip trip) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedToggle(
            options: [
              AppStrings.of(context, 'storyMode'),
              AppStrings.of(context, 'compactMode'),
            ],
            selectedIndex: _mode,
            onSelected: (i) => setState(() => _mode = i),
          ),
        ),
        const SizedBox(height: 16),
        // Bảng phân bổ ngân sách nằm ở ĐẦU tab Lịch trình, chế độ Câu chuyện
        if (_mode == 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _BudgetCard(trip: trip),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  /// Thân tab Lịch trình (dưới hàng chip ngày đã ghim): tiêu đề ngày,
  /// hoạt động theo ngày + gợi ý 'Mọi người hay đến'.
  Widget _buildItineraryBody(BuildContext context, Trip trip) {
    final dayActivities = trip.activities
        .where((a) => a.dayIndex == _selectedDay)
        .toList();
    final dayCostVnd = dayActivities.fold<int>(0, (s, a) => s + a.costVnd);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.of(context, 'dayNumber').replaceFirst('{n}', '$_selectedDay'),
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${dayActivities.length} ${AppStrings.of(context, 'stops')} · ${formatVndShort(dayCostVnd)}',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (_mode == 0)
                Transform.rotate(
                  angle: -0.21,
                  child: Container(
                    width: 58,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 2),
                    ),
                    child: Text(
                      'DAY\n${_selectedDay.toString().padLeft(2, '0')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (dayActivities.isEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Column(
                children: [
                  const GruntMascot(size: 88),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.of(context, 'addActivityToDay').replaceFirst('{n}', '$_selectedDay'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.of(context, 'tapPlusHint'),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else if (_mode == 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: dayActivities
                  .asMap()
                  .entries
                  .map(
                    (e) => _StoryActivityCard(
                      activity: e.value,
                      index: e.key,
                    ),
                  )
                  .toList(),
            ),
          ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              // Hàng hoạt động của CHÍNH chuyến này không có nút ⊕:
              // điểm đã nằm trong lịch trình rồi, thêm nữa chỉ tạo
              // bản trùng (nút ⊕ chỉ có nghĩa ở Shared trip / "Mọi
              // người hay đến", nơi điểm được thêm VÀO chuyến này).
              children: dayActivities
                  .map((a) => _CompactStopRow(activity: a))
                  .toList(),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 4),
          child: Text(
            AppStrings.of(context, 'popularNearby'),
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            AppStrings.of(context, 'popularNearbySub'),
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _nearbyPopular.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final p = _nearbyPopular[i];
              return GestureDetector(
                onTap: () => context.push('/place/${p.$1}'),
                child: SizedBox(
                  width: 196,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          AppImage(
                            path: p.$7,
                            width: 196,
                            height: 126,
                            borderRadius: 16,
                          ),
                          // Điểm đã thêm vào chuyến này thì không còn
                          // nút ⊕.
                          if (!_addedPopular.contains(i))
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () async {
                                  await ref
                                      .read(tripListProvider.notifier)
                                      .addActivity(
                                        trip.id,
                                        TripActivity(
                                          id:
                                              'a_${DateTime.now().millisecondsSinceEpoch}',
                                          dayIndex: _selectedDay,
                                          time: '09:00',
                                          title: p.$2,
                                          category: 'Tham quan',
                                          costVnd: 0,
                                        ),
                                      );
                                  if (!context.mounted) return;
                                  setState(() => _addedPopular.add(i));
                                  showTopAppToast(context, 'Đã thêm');
                                },
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.cardBg(context),
                                    shape: BoxShape.circle,
                                    boxShadow: AppColors.cardShadow,
                                  ),
                                  child: Icon(
                                    Icons.add,
                                    size: 20,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          RatingText(rating: p.$3, count: p.$4, size: 12.5),
                          Expanded(
                            child: Text(
                              ' · ${p.$5}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.$6,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExpensesTab(BuildContext context, Trip trip) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(18),
              boxShadow: AppColors.isDark(context)
                  ? null
                  : AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedNumber(
                        value: trip.totalExpenseVnd,
                        suffix: 'đ',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatDotCount(trip.perPersonVnd)}đ/${AppStrings.of(context, 'perPerson')} · ${trip.expenses.length} ${AppStrings.of(context, 'expenseItems')}',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: () => context.push('/budget/add?tripId=${trip.id}'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.greenPin,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            icon: const Icon(Icons.add),
            label: Text(
              AppStrings.of(context, 'addExpense'),
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          // Quyết toán đầy đủ: sổ cái theo danh mục, cảnh báo vượt
          // ngân sách, nợ đã tối giản, nhắc nợ, xác nhận đã trả.
          OutlinedButton.icon(
            onPressed: () =>
                context.push('/trips/${trip.id}/settlement'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            icon: const Icon(Icons.account_balance_wallet_outlined),
            label: Text(
              AppStrings.of(context, 'settlement'),
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          if (trip.expenses.isEmpty)
            _TabEmptyState(
              message: AppStrings.of(context, 'noExpensesYet'),
            )
          else
            ...trip.expenses.map(
              (e) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(
                    e.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${e.category} · ${e.paidBy} trả · ${e.dateLabel}',
                  ),
                  trailing: Text(
                    formatVndShort(e.amountVnd),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Tab Kỷ niệm — trả về sliver để lưới ảnh lazy thật.
  ///
  /// Trước đây dùng `GridView.builder(shrinkWrap: true,
  /// NeverScrollableScrollPhysics)` bọc trong `SliverToBoxAdapter`: lưới
  /// phải đo hết chiều cao nên Flutter build + decode TOÀN BỘ ảnh kỷ
  /// niệm ngay khi mở tab (dù user chưa cuộn tới). Nay dùng [SliverGrid]
  /// trực tiếp trong [CustomScrollView] của màn này nên chỉ ô nào vào
  /// viewport mới được build/decode; ảnh trong ô cũng chỉ decode đúng
  /// cỡ ô (xem `memCacheWidth` dưới đây).
  List<Widget> _buildMemoriesSlivers(BuildContext context, Trip trip) {
    final head = SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Kỷ niệm của mình: thêm ảnh (thư viện/ảnh mẫu) + ghi chú
            // checklist, lưu local theo chuyến này.
            FilledButton.icon(
              key: const ValueKey('memories_entry_button'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      MemoriesScreen(tripId: trip.id, tripTitle: trip.title),
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryFilled,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text(
                'Ảnh & ghi chú của tôi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.push('/travel-book?tripId=${trip.id}'),
              icon: const Icon(Icons.auto_stories_outlined, size: 18),
              label: Text(AppStrings.of(context, 'createPhotoBook')),
            ),
          ],
        ),
      ),
    );
    if (trip.memoryLabels.isEmpty) {
      return [
        head,
        SliverToBoxAdapter(
          child: _TabEmptyState(
            message: AppStrings.of(context, 'noMemoriesYet'),
          ),
        ),
      ];
    }
    // Cỡ ô lưới (pixel vật lý) để giới hạn decode ảnh: lưới 2 cột,
    // padding ngang 16×2, khoảng giữa 10, ô vuông (childAspectRatio
    // mặc định 1.0).
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cellSize =
        ((MediaQuery.sizeOf(context).width - 32 - 10) / 2 * dpr).round();
    return [
      head,
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: trip.memoryLabels.length,
          itemBuilder: (_, i) {
            final gallery = trip.galleryImages;
            final img = gallery.isNotEmpty
                ? gallery[i % gallery.length]
                : _coverImageForTrip(trip);
            // Chạm ảnh kỷ niệm -> xem ảnh toàn màn hình, lướt hết gallery.
            return GestureDetector(
              onTap: () => openPhotoViewer(
                context,
                PhotoViewerArgs(
                  images: gallery.isNotEmpty ? gallery : [img],
                  initialIndex: gallery.isNotEmpty ? i % gallery.length : 0,
                  title: trip.title,
                  subtitle: trip.memoryLabels[i],
                  placeThumb: img,
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AppImage(
                      path: img,
                      borderRadius: 18,
                      memCacheWidth: cellSize,
                      memCacheHeight: cellSize,
                    ),
                  ),
                  const Positioned.fill(child: HeroGradient(height: 90)),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Text(
                      trip.memoryLabels[i],
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black45,
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget _buildNotesTab(BuildContext context, Trip trip) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteCtrl,
                  decoration: InputDecoration(
                    hintText: AppStrings.of(context, 'addNoteHint'),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  ref
                      .read(tripListProvider.notifier)
                      .addNote(trip.id, _noteCtrl.text, isTodo: true);
                  _noteCtrl.clear();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                child: Text(AppStrings.of(context, 'add')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (trip.notes.isEmpty)
            _TabEmptyState(message: AppStrings.of(context, 'noNotesYet'))
          else
            ...trip.notes.map(
              (n) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: CheckboxListTile(
                  value: n.done,
                  onChanged: n.isTodo
                      ? (_) => ref
                            .read(tripListProvider.notifier)
                            .toggleNote(trip.id, n.id)
                      : null,
                  title: Text(
                    n.text,
                    style: TextStyle(
                      decoration: n.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({
    required this.trip,
    required this.tab,
    required this.tabs,
    required this.onTabSelected,
    required this.onMembersTap,
    required this.onChatTap,
  });

  final Trip trip;
  final int tab;
  final List<String> tabs;
  final ValueChanged<int> onTabSelected;

  /// Mở sheet quản lý thành viên.
  final VoidCallback onMembersTap;

  /// Mở phòng chat nhóm của chuyến này.
  final VoidCallback onChatTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 314,
      child: Stack(
        children: [
          AppImage(
            path: _coverImageForTrip(trip),
            width: double.infinity,
            height: 290,
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 290,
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
                      onTap: () => context.pop(),
                    ),
                    const Spacer(),
                    Semantics(
                      button: true,
                      label: 'Chat nhóm chuyến đi',
                      child: Tooltip(
                        message: 'Chat nhóm',
                        child: CircleIconButton(
                          icon: Icons.chat_bubble_outline,
                          onTap: onChatTap,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.picture_as_pdf_outlined,
                      onTap: () => context.push('/trips/${trip.id}/export'),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Icons.more_vert,
                      onTap: () => showTopAppToast(
                        context,
                        'Mã mời: ${trip.inviteCode}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.title,
                  style: const TextStyle(
                    fontSize: 26,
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
                      trip.dateRangeLabel,
                      style: const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: onMembersTap,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people_outline,
                            size: 15,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${trip.members.length}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${trip.activities.length} ${AppStrings.of(context, 'activities')}',
                      style: const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: List.generate(tabs.length, (i) {
                  final selected = i == tab;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => onTabSelected(i),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.accentPink
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tabs[i],
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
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
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final byCat = <String, int>{
      'Ăn uống': 0,
      'Di chuyển': 0,
      'Hoạt động': 0,
      'Khác': 0,
    };
    for (final e in trip.expenses) {
      final k = byCat.containsKey(e.category) ? e.category : 'Khác';
      byCat[k] = (byCat[k] ?? 0) + e.amountVnd;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                  fontFamily: 'BeVietnamPro',
                ),
                children: [
                  TextSpan(
                    text: '${formatVndShort(trip.totalExpenseVnd)} ',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  TextSpan(
                    text:
                        '${AppStrings.of(context, 'totalLabel')} · ${formatDotCount(trip.perPersonVnd)} VND ${AppStrings.of(context, 'perPersonSuffix')}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    _SplitRow(
                      AppStrings.of(context, 'catFood'),
                      formatVndShort(byCat['Ăn uống'] ?? 0),
                      AppColors.catFood,
                    ),
                    const SizedBox(height: 10),
                    _SplitRow(
                      AppStrings.of(context, 'catActivity'),
                      formatVndShort(byCat['Hoạt động'] ?? 0),
                      AppColors.catActivity,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    _SplitRow(
                      AppStrings.of(context, 'catTransport'),
                      formatVndShort(byCat['Di chuyển'] ?? 0),
                      AppColors.catTransport,
                    ),
                    const SizedBox(height: 10),
                    _SplitRow(
                      AppStrings.of(context, 'catOther'),
                      formatVndShort(byCat['Khác'] ?? 0),
                      AppColors.catOther,
                    ),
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

class _SplitRow extends StatelessWidget {
  const _SplitRow(this.label, this.value, this.dot);

  final String label;
  final String value;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
      ],
    );
  }
}

/// Thẻ ảnh kiểu Polaroid nghiêng: ảnh có sẵn, viền
/// trắng dày, caption + chip giá, huy hiệu giờ tròn chồng lên góc phải,
/// xoay nhẹ xen kẽ trái/phải.
class _StoryActivityCard extends StatelessWidget {
  const _StoryActivityCard({required this.activity, required this.index});

  final TripActivity activity;
  final int index;

  @override
  Widget build(BuildContext context) {
    final tilt = index.isEven ? -0.018 : 0.018;
    return Transform.rotate(
      angle: tilt,
      child: Container(
        margin: const EdgeInsets.only(bottom: 22),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: AppImage(
                    path: _storyPhotoFor(activity, index),
                    width: double.infinity,
                    height: 190,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  activity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  activity.note?.trim().isNotEmpty == true
                      ? activity.note!
                      : activity.category,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
                if (activity.costVnd > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 15,
                          color: Colors.black54,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          formatVndShort(activity.costVnd),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            // Huy hiệu giờ tròn chồng lên góc phải.
            Positioned(
              top: -16,
              right: 2,
              child: Transform.rotate(
                angle: -0.12,
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.accentPink,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    activity.time,
                    style: const TextStyle(
                      color: AppColors.accentPink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactStopRow extends StatelessWidget {
  const _CompactStopRow({required this.activity});

  final TripActivity activity;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.time,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  '${activity.distanceKm} km',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                Text(
                  activity.costVnd > 0
                      ? '${activity.category} · ${formatVndShort(activity.costVnd)}'
                      : activity.category,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Header ghim cho hàng chip chọn ngày (tab Lịch trình, màn chi tiết
/// trip của mình). Chiều cao cố định = đệm status bar + cao chip (36) +
/// đệm dưới (14): khi cuộn tới, hàng chip dừng ngay dưới status bar với
/// nền đặc, không trượt lên dính sát/che bởi status bar.
///
/// Đánh đổi nhỏ: khi chưa cuộn, khoảng cách từ bảng ngân sách xuống hàng
/// chip cũng tăng thêm bằng chiều cao status bar (đệm luôn nằm trong
/// header) — chấp nhận để chip không bao giờ bị status bar che.
class _DayChipsHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _DayChipsHeaderDelegate({
    required this.dayCount,
    required this.selectedDay,
    required this.topPadding,
    required this.onSelected,
  });

  final int dayCount;
  final int selectedDay;
  final double topPadding;
  final ValueChanged<int> onSelected;

  @override
  double get minExtent => topPadding + 36 + 14;

  @override
  double get maxExtent => topPadding + 36 + 14;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: AppColors.screenBg(context),
      padding: EdgeInsets.only(top: topPadding, bottom: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (var i = 0; i < dayCount; i++) ...[
              _DayChip(
                label: AppStrings.of(context, 'dayChip')
                    .replaceFirst('{n}', '${i + 1}'),
                selected: selectedDay == i + 1,
                onTap: () => onSelected(i + 1),
              ),
              if (i == 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: AppColors.textSecondary(context),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_DayChipsHeaderDelegate oldDelegate) =>
      dayCount != oldDelegate.dayCount ||
      selectedDay != oldDelegate.selectedDay ||
      topPadding != oldDelegate.topPadding;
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
          color: selected
              ? AppColors.cardBg(context)
              : AppColors.surfaceBg(context).withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
          boxShadow: selected && !AppColors.isDark(context)
              ? AppColors.cardShadow
              : null,
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.textPrimary(context)
                : AppColors.textSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _TabEmptyState extends StatelessWidget {
  const _TabEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            const GruntMascot(size: 88),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
