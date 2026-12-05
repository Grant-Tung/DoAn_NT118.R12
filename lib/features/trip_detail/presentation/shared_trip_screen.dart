import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../auth/application/auth_provider.dart';

/// Ảnh polaroid cho một điểm dừng ngày 1 của trip được chia sẻ.
///
/// Khớp từ khóa theo tên stop (không phân biệt hoa/thường, từ khóa cụ thể
/// được ưu tiên trước). Màn này chỉ có dữ liệu ngày 1 (`_day1Stops`) nên
/// chỉ sửa ảnh cho ngày 1 — ngày 2/3 không có dữ liệu stop nên không đụng.
/// Không có ảnh máy bay trong kho ảnh nên stop sân bay dùng ảnh phương
/// tiện `hanoiTrainStreet` (đường tàu); tuyệt đối không dùng ảnh đồ ăn
/// cho stop này. Stop nào không khớp từ khóa thì fallback xoay vòng
/// `_stopPhotos` như cũ.
String photoForStop(String stopName, int index) {
  final name = stopName.toLowerCase();

  // 1. Sân bay — phương tiện.
  if (name.contains('sân bay') ||
      name.contains('cảng hàng không') ||
      name.contains('phú bài')) {
    return AppImages.hanoiTrainStreet;
  }

  // 2. Khách sạn / resort.
  if (name.contains('khách sạn') ||
      name.contains('melia') ||
      name.contains('meliá') ||
      name.contains('vinpearl') ||
      name.contains('resort')) {
    return AppImages.resortPool;
  }

  // 3. Di tích: chùa Thiên Mụ / pagoda -> ảnh chùa; còn lại -> thành.
  if (name.contains('thiên mụ') || name.contains('pagoda')) {
    return AppImages.hueTemple;
  }
  if (name.contains('chùa') ||
      name.contains('đền') ||
      name.contains('lăng') ||
      name.contains('cung') ||
      name.contains('thành') ||
      name.contains('citadel')) {
    return AppImages.hueCitadel;
  }

  // 4. Đồ ăn.
  if (name.contains('cà phê') || name.contains('coffee')) {
    return AppImages.coffee;
  }
  if (name.contains('ốc') || name.contains('hải sản')) {
    return AppImages.seafood;
  }
  if (name.contains('phở')) {
    return AppImages.pho;
  }
  if (name.contains('bún')) {
    return AppImages.bunCha;
  }
  if (name.contains('quán') ||
      name.contains('cơm') ||
      name.contains('chè') ||
      name.contains('food')) {
    return AppImages.bunCha;
  }

  // 5. Biển / bãi tắm.
  if (name.contains('biển') ||
      name.contains('bãi') ||
      name.contains('beach')) {
    return AppImages.daNangBeach;
  }

  // 6. Không khớp từ khóa: fallback xoay vòng như cũ.
  final fallback = _SharedTripDetailScreenState._stopPhotos;
  return fallback[index % fallback.length];
}

/// Trip ĐƯỢC CHIA SẺ (Hình 14.4–14.7) — KHÔNG có tab nào, trang cuộn dọc.
/// Tách riêng khỏi TripDetailScreen của chính mình (Hình 14.19, 4 tab).
class SharedTripDetailScreen extends ConsumerStatefulWidget {
  const SharedTripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<SharedTripDetailScreen> createState() =>
      _SharedTripDetailScreenState();
}

class _SharedTripDetailScreenState
    extends ConsumerState<SharedTripDetailScreen> {
  final _scrollCtrl = ScrollController();
  final _commentCtrl = TextEditingController();
  bool _collapsed = false;
  int _mode = 0; // 0 = Câu chuyện, 1 = Lịch trình gọn
  bool _following = false;
  bool _liked = false;
  int _likes = 19;

  // 8 nhóm tổng cộng 27 điểm đến (Hình 14.4)
  static const _stopCategories = <String, (int, IconData)>{
    'Nhà hàng': (11, Icons.restaurant),
    'Điểm tham quan': (5, Icons.account_balance),
    'Tâm linh': (4, Icons.temple_buddhist),
    'Thiên nhiên': (2, Icons.park),
    'Mua sắm': (2, Icons.shopping_bag),
    'Phương tiện': (1, Icons.directions_bus),
    'Khách sạn': (1, Icons.bed),
    'Giải trí': (1, Icons.celebration),
  };

  // Ảnh minh họa cho từng điểm dừng ngày 1 (ảnh thật). Chỉ còn là
  // fallback xoay vòng cho stop không khớp từ khóa trong photoForStop.
  static const _stopPhotos = [
    AppImages.hueTemple,
    AppImages.bunCha,
    AppImages.hueCitadel,
    AppImages.hueTemple,
    AppImages.hoiAnLanterns,
    AppImages.pho,
    AppImages.resortPool,
    AppImages.hueTemple,
    AppImages.seafood,
    AppImages.coffee,
  ];

  static const _budgetSplit = [
    ('Ăn uống', '2,68 Tr đ', AppColors.catFood),
    ('Di chuyển', '158 N đ', AppColors.catTransport),
    ('Hoạt động', '2,9 Tr đ', AppColors.catActivity),
    ('Khác', '4,13 Tr đ', AppColors.catOther),
  ];

  static const _day1Stops = [
    (
      '05:30',
      'Cảng hàng không Quốc tế...',
      'Cảng hàng không Quốc tế Nội Bài ...',
      Icons.directions_bus,
      '200 N đ',
    ),
    (
      '08:30',
      'Quán Hương - Bèo ...',
      '31/177 Phan Đình Phùng, Thu...',
      Icons.restaurant,
      '285 N đ',
    ),
    (
      '09:00',
      'Cung An Định',
      '179 Phan Đình Phùng, Thuận ...',
      Icons.account_balance,
      '420 N đ',
    ),
    (
      '10:00',
      'Lăng vua Tự Đức - ...',
      'Tổ dân phố Thượng Ba, quậ...',
      Icons.temple_buddhist,
      '1,13 Tr đ',
    ),
    (
      '11:00',
      'Làng hương Thủy Xuân',
      '62 Huyền Trân Công Chúa, Thủy Xuân...',
      Icons.temple_buddhist,
      '',
    ),
    (
      '12:00',
      'Cơm niêu Chạn',
      '1 Nguyễn Thái Học, Thuận ...',
      Icons.restaurant,
      '1,09 Tr đ',
    ),
    (
      '14:00',
      'Meliá Vinpearl Hue',
      'Meliá Vinpearl Hue, Hùng Vươ...',
      Icons.bed,
      '57 N đ',
    ),
    (
      '17:00',
      'Thiên Mụ Pagoda',
      'Kim Long, Huế, Vietnam',
      Icons.temple_buddhist,
      '364 N đ',
    ),
    (
      '19:00',
      'Ốc triều thủy',
      'Ốc triều thủy, 23/19 Đặng Vă...',
      Icons.restaurant,
      '671 N đ',
    ),
    (
      '21:26',
      'Chè Hẻm',
      '1 kiệt, 29 Hùng Vương, Thuận Hóa, Hu...',
      Icons.restaurant,
      '',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final c = _scrollCtrl.offset > 200;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userName =
        ref.watch(authProvider).user?.displayName ?? 'Tùng Công (Grunt)';

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollCtrl,
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: AppColors.surfaceBg(context),
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => context.pop(),
                  ),
                ),
                actions: [
                  CircleIconButton(
                    icon: Icons.share_outlined,
                    onTap: () =>
                        showTopAppToast(context, 'Đã sao chép liên kết'),
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(icon: Icons.more_horiz, onTap: () {}),
                  const SizedBox(width: 12),
                ],
                title: _collapsed
                    ? Text(
                        'Huế 3N2D 2026',
                        style: TextStyle(
                          color: AppColors.textPrimary(context),
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      )
                    : null,
                flexibleSpace: FlexibleSpaceBar(
                  background: AppImage(path: AppImages.hueTemple),
                ),
              ),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: _buildTicketCard(context),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _buildStatsRow(context),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _buildActionButtons(context),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(
                    'chuyến đi team building vui vẻ',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '27 ĐIỂM ĐẾN',
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.5,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _stopCategories.entries.map((e) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardBg(context),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  e.value.$2,
                                  size: 18,
                                  color: AppColors.textBody(context),
                                ),
                                const SizedBox(width: 6),
                                RichText(
                                  text: TextSpan(
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textPrimary(context),
                                      fontFamily: 'BeVietnamPro',
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '${e.value.$1} ',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      TextSpan(text: e.key),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              // Bảng phân bổ ngân sách chỉ hiện ở chế độ Câu chuyện (Hình 14.5)
              if (_mode == 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _buildBudgetCard(context),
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
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: _mode == 0
                      ? _buildStoryView(context)
                      : _buildCompactView(context),
                ),
              ),
              // Chừa chỗ cho ô bình luận ghim dưới (54 cao + 20 cách đáy)
              // để chip/nội dung cuối không bị che.
              const SliverToBoxAdapter(child: SizedBox(height: 130)),
            ],
          ),
          // Ô bình luận ghim ở dưới (Hình 14.4)
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(27),
                boxShadow: AppColors.isDark(context)
                    ? null
                    : AppColors.cardShadow,
                border: Border.all(color: AppColors.border(context)),
              ),
              child: Row(
                children: [
                  AppAvatar(
                    imagePath: AppImages.man2,
                    name: userName,
                    color: AppColors.primary,
                    radius: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _commentCtrl,
                      decoration: InputDecoration(
                        hintText: 'Viết bình luận...',
                        hintStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      if (_commentCtrl.text.trim().isEmpty) return;
                      _commentCtrl.clear();
                      showTopAppToast(context, 'Đã gửi bình luận');
                    },
                    icon: Icon(
                      Icons.send,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 16,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(width: 4),
              Text(
                'HUẾ',
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Huế 3N2D 2026',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '13.11 → 15.11.2026',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 14),
          const Row(
            children: [
              _StatCell(label: 'NGÀY', value: '3'),
              _StatCell(label: 'ĐIỂM', value: '27'),
              _StatCell(label: 'NGƯỜI', value: '12'),
              _StatCell(label: 'MỖI NGƯỜI', value: '822.342đ'),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = (constraints.maxWidth / 10).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  count,
                  (_) => Container(
                    width: 5,
                    height: 1,
                    color: AppColors.border(context),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              AppAvatar(
                imagePath: AppImages.woman2,
                name: 'k',
                color: AppColors.primary,
                radius: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'kimdidau',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      'cùng 11 người · đăng 21 thg 6',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _following = !_following),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _following
                        ? AppColors.primary
                        : AppColors.surfaceBg(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: Text(
                    _following ? 'Đang theo dõi' : 'Theo dõi',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _following
                          ? Colors.white
                          : AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context) {
    final style = TextStyle(
      fontSize: 13,
      color: AppColors.textSecondary(context),
    );
    return Row(
      children: [
        GestureDetector(
          onTap: () => setState(() {
            _liked = !_liked;
            _likes += _liked ? 1 : -1;
          }),
          child: Row(
            children: [
              Icon(
                _liked ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: _liked
                    ? AppColors.accentPink
                    : AppColors.textSecondary(context),
              ),
              const SizedBox(width: 4),
              Text('$_likes', style: style),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Icon(
          Icons.chat_bubble_outline,
          size: 19,
          color: AppColors.textSecondary(context),
        ),
        const SizedBox(width: 4),
        Text('5', style: style),
        const Spacer(),
        Icon(Icons.copy, size: 17, color: AppColors.textSecondary(context)),
        const SizedBox(width: 4),
        Text('17 lượt dùng', style: style),
        const SizedBox(width: 10),
        Icon(
          Icons.visibility_outlined,
          size: 19,
          color: AppColors.textSecondary(context),
        ),
        const SizedBox(width: 4),
        Text('2036 lượt xem', style: style),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      children: [
        _ActionPill(
          icon: Icons.play_circle_outline,
          label: 'Video',
          onTap: () => showTopAppToast(context, 'Video kỷ niệm (PRO)'),
        ),
        const SizedBox(width: 8),
        _ActionPill(
          icon: Icons.map_outlined,
          label: 'Map',
          onTap: () => context.go('/map'),
        ),
        const SizedBox(width: 8),
        _ActionPill(
          icon: Icons.copy,
          label: 'Copy',
          pink: true,
          onTap: () => showTopAppToast(context, 'Đã sao chép lịch trình'),
        ),
      ],
    );
  }

  Widget _buildBudgetCard(BuildContext context) {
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
                    text: '9,87 Tr đ ',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const TextSpan(text: 'tổng · 822.342 VND / người'),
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
                    _budgetRow(context, _budgetSplit[0]),
                    const SizedBox(height: 10),
                    _budgetRow(context, _budgetSplit[2]),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    _budgetRow(context, _budgetSplit[1]),
                    const SizedBox(height: 10),
                    _budgetRow(context, _budgetSplit[3]),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _budgetRow(BuildContext context, (String, String, Color) entry) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: entry.$3, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            entry.$1,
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
          entry.$2,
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

  Widget _buildStoryView(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NGÀY 1 · TH 6 13.11',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ngày 1',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    '${_day1Stops.length} điểm · 05:30 – 21:26',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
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
        // Render ĐỦ 10 điểm dừng ngày 1 (trước đây chỉ hiện 2 polaroid
        // đầu, user tưởng danh sách điểm đến trống).
        ..._day1Stops.indexed.map((entry) {
          final i = entry.$1;
          final stop = entry.$2;
          return Padding(
            padding: EdgeInsets.only(
              bottom: i == _day1Stops.length - 1 ? 0 : 14,
            ),
            child: _storyPolaroid(
              context,
              photoForStop(stop.$2, i),
              stop,
            ),
          );
        }),
      ],
    );
  }

  Widget _storyPolaroid(
    BuildContext context,
    String img,
    (String, String, String, IconData, String) stop,
  ) {
    // Chạm ảnh polaroid -> xem ảnh toàn màn hình.
    return GestureDetector(
      onTap: () => openPhotoViewer(
        context,
        PhotoViewerArgs(images: [img], title: stop.$2, subtitle: stop.$3),
      ),
      child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AppImage(path: img,
                width: double.infinity,
                height: 176,
                borderRadius: 10,
              ),
              Positioned(
                top: -10,
                right: -6,
                child: Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8590C),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text(
                    stop.$1,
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
            stop.$2,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            stop.$3,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary(context),
            ),
          ),
          if (stop.$5.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.screenBg(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                stop.$5,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }

  Widget _buildCompactView(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'NGÀY 1 · TH 6 13.11',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
            Text(
              '4,29 Tr đ',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ..._day1Stops.map(
          (stop) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  child: Text(
                    stop.$1,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.cardBg(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    stop.$4,
                    size: 17,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stop.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      Text(
                        stop.$5.isNotEmpty
                            ? '${stop.$3} · ${stop.$5}'
                            : stop.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => showTopAppToast(context, 'Đã thêm'),
                  icon: const Icon(
                    Icons.add_circle_outline,
                    color: AppColors.accentPink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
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
          color: pink ? AppColors.accentPink : AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(22),
          border: pink ? null : Border.all(color: AppColors.border(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: pink ? Colors.white : AppColors.textPrimary(context),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: pink ? Colors.white : AppColors.textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
