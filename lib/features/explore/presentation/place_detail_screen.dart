import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/sky_background.dart';
import '../application/explore_provider.dart';
import '../data/explore_models.dart';

/// Chi tiết địa điểm theo Hình 14.23–14.25 (Hồ Hoàn Kiếm).
class PlaceDetailScreen extends ConsumerStatefulWidget {
  const PlaceDetailScreen({super.key, required this.placeId});

  final String placeId;

  @override
  ConsumerState<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends ConsumerState<PlaceDetailScreen> {
  final _scrollCtrl = ScrollController();
  bool _collapsed = false;
  bool _expandedDesc = false;
  bool _showMap = false;
  bool _showPosts = false;

  static const _tours = [
    (
      'Thang Long Water Puppet Show Ticket in Hanoi',
      '119.802 VND',
      4.5,
      3300,
      'assets/images/placeholders/puppet.jpg',
    ),
    (
      'Hanoi Sightseeing Double-Decker Bus Ticket',
      '135.600 VND',
      4.3,
      2500,
      'assets/images/placeholders/cathedral.jpg',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final c = _scrollCtrl.offset > 50;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _openSaveOrAddSheet(BuildContext context, PlaceSummary place) {
    final noteCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Lưu hoặc thêm',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                CircleIconButton(
                  icon: Icons.close,
                  size: 34,
                  onTap: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    place.image,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        place.address,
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
            const SizedBox(height: 16),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.description_outlined),
                hintText:
                    'Vì sao bạn lưu nơi này? Món nên thử, ai giới thiệu...',
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _SheetActionTile(
              icon: Icons.add_location_alt_outlined,
              title: 'Thêm vào chuyến đi',
              subtitle: 'Chọn trip và ngày để đưa item này vào lịch trình',
              onTap: () {
                Navigator.pop(ctx);
                showTopAppToast(context, 'Đã thêm');
                context.push('/trips');
              },
            ),
            const SizedBox(height: 10),
            _SheetActionTile(
              icon: place.isSaved ? Icons.bookmark : Icons.bookmark_border,
              title: 'Lưu lại',
              subtitle: 'Giữ lại để xem nhanh trong Profile',
              onTap: () {
                ref.read(exploreProvider.notifier).toggleSavePlace(place.id);
                Navigator.pop(ctx);
                showTopAppToast(
                  context,
                  place.isSaved ? 'Đã bỏ lưu' : 'Đã thêm',
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreProvider);
    final place = state.places.cast<PlaceSummary?>().firstWhere(
      (p) => p?.id == widget.placeId,
      orElse: () => state.places.isNotEmpty ? state.places.first : null,
    );

    if (place == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết địa điểm')),
        body: const Center(child: Text('Không tìm thấy địa điểm')),
      );
    }

    final gallery = [
      place.image,
      'assets/images/placeholders/forest.jpg',
      place.image,
    ];

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openSaveOrAddSheet(context, place),
        backgroundColor: AppColors.accentPink,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      body: SkyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Top app bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back,
                      onTap: () => context.pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _collapsed
                          ? Text(
                              place.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary(context),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    CircleIconButton(
                      icon: Icons.send_outlined,
                      onTap: () =>
                          showTopAppToast(context, 'Đã sao chép liên kết'),
                    ),
                    const SizedBox(width: 6),
                    CircleIconButton(
                      icon: Icons.location_on_outlined,
                      onTap: () => showTopAppToast(
                        context,
                        'Mở chỉ đường Google Maps',
                      ),
                    ),
                    const SizedBox(width: 6),
                    CircleIconButton(
                      icon: Icons.more_horiz,
                      onTap: () => _openSaveOrAddSheet(context, place),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      if (place.originalName != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.translate,
                              size: 16,
                              color: AppColors.textSecondary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Tên gốc: ${place.originalName}',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppColors.textSecondary(context),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              place.address,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          RatingText(
                            rating: place.rating,
                            count: formatDotCount(place.reviewCount),
                            size: 15,
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.greenPin.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.park,
                                  size: 16,
                                  color: AppColors.greenPin,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  place.category,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => context.push('/trips'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.route,
                              size: 17,
                              color: AppColors.textPrimary(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Có trong ${place.itineraryCount} lịch trình',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: AppColors.textPrimary(context),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => setState(() => _expandedDesc = !_expandedDesc),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Xem chi tiết',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: AppColors.textSecondary(context),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Thư viện ảnh ngang (Hình 14.23)
                      SizedBox(
                        height: 176,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: gallery.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              gallery[i],
                              width: i == 0 ? 270 : 180,
                              height: 176,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              place.description,
                              maxLines: _expandedDesc ? null : 6,
                              overflow: _expandedDesc
                                  ? TextOverflow.visible
                                  : TextOverflow.fade,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: AppColors.textBody(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.translate,
                            size: 18,
                            color: AppColors.textSecondary(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton.icon(
                          onPressed: () =>
                              setState(() => _expandedDesc = !_expandedDesc),
                          icon: Icon(
                            _expandedDesc
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 18,
                          ),
                          label: Text(_expandedDesc ? 'Thu gọn' : 'Xem thêm'),
                        ),
                      ),
                      // Hai mục thu gọn: Bản đồ & Bài viết (Hình 14.23–14.24)
                      _CollapsibleTile(
                        icon: Icons.map_outlined,
                        title: 'Bản đồ',
                        expanded: _showMap,
                        onTap: () => setState(() => _showMap = !_showMap),
                        child: SizedBox(
                          height: 160,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: LatLng(place.lat, place.lng),
                                initialZoom: 15,
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName:
                                      'app.ondetour.goroute_fe',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: LatLng(place.lat, place.lng),
                                      width: 36,
                                      height: 36,
                                      child: const Icon(
                                        Icons.location_on,
                                        color: AppColors.accentPink,
                                        size: 32,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _CollapsibleTile(
                        icon: Icons.article_outlined,
                        title: 'Bài viết',
                        expanded: _showPosts,
                        onTap: () => setState(() => _showPosts = !_showPosts),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Giờ mở cửa: ${place.openHours}. Xem thêm bài viết check-in ở bên dưới.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Tour & Hoạt động (Hình 14.24)
                      Text(
                        'Tour & Hoạt động',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 236,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _tours.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final t = _tours[i];
                            return GestureDetector(
                              onTap: () => context.push('/marketplace'),
                              child: SizedBox(
                                width: 192,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          child: Image.asset(
                                            t.$5,
                                            width: 192,
                                            height: 152,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: GestureDetector(
                                            onTap: () => showTopAppToast(
                                              context,
                                              'Đã thêm',
                                            ),
                                            child: Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: AppColors.cardBg(context)
                                                    .withValues(alpha: 0.9),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.bookmark_border,
                                                size: 18,
                                                color: AppColors.textPrimary(
                                                  context,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      t.$1,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Text(
                                          '${t.$2} · ',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: RatingText(
                                              rating: t.$3,
                                              count: formatDotCount(t.$4),
                                              size: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Nút Check-in viền đứt (Hình 14.24)
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () => context.push('/checkin'),
                          child: CustomPaint(
                            painter: _DashedPillPainter(
                              color: AppColors.textSecondary(context),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.camera_alt_outlined,
                                    size: 18,
                                    color: AppColors.textPrimary(context),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Check-in',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      // Đánh giá mẫu (Hình 14.24–14.25)
                      _ReviewBlock(
                        author: 'quyen nguyen',
                        avatarColor: const Color(0xFF8B5CF6),
                        time: '3 thg 12, 2026 20:42',
                        place: place,
                        text: 'Ngỡ như mùa Thu Hà Nội về lần nữa',
                        subLabel: 'Không gian',
                        subScore: 5,
                        likes: 5,
                        images: gallery,
                      ),
                      const SizedBox(height: 20),
                      _ReviewBlock(
                        author: 'kimdidau',
                        avatarColor: const Color(0xFF22A06B),
                        time: '3 thg 12, 2026 17:20',
                        place: place,
                        text: 'Hồ Gươm mùa thu bây giờ mới đến sao',
                        likes: 2,
                        images: gallery,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollapsibleTile extends StatelessWidget {
  const _CollapsibleTile({
    required this.icon,
    required this.title,
    required this.expanded,
    required this.onTap,
    required this.child,
  });

  final IconData icon;
  final String title;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: AppColors.textPrimary(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: AppColors.textSecondary(context),
                ),
              ],
            ),
          ),
        ),
        if (expanded) child,
      ],
    );
  }
}

class _ReviewBlock extends StatelessWidget {
  const _ReviewBlock({
    required this.author,
    required this.avatarColor,
    required this.time,
    required this.place,
    required this.text,
    required this.likes,
    required this.images,
    this.subLabel,
    this.subScore,
  });

  final String author;
  final Color avatarColor;
  final String time;
  final PlaceSummary place;
  final String text;
  final int likes;
  final List<String> images;
  final String? subLabel;
  final int? subScore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AuthorAvatar(name: author, color: avatarColor, size: 42),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    author,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.info_outline, size: 20, color: AppColors.muted),
            const SizedBox(width: 10),
            const Icon(Icons.more_horiz, size: 20, color: AppColors.muted),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.location_on, size: 15, color: AppColors.accentPink),
            const SizedBox(width: 4),
            Text(
              '${place.name}  ',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            RatingText(
              rating: place.rating,
              count: formatDotCount(place.reviewCount),
              size: 13,
            ),
          ],
        ),
        Text(
          place.address,
          style: TextStyle(
            fontSize: 12,
            fontStyle: FontStyle.italic,
            color: AppColors.textSecondary(context),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          text,
          style: TextStyle(fontSize: 14, color: AppColors.textBody(context)),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            ...List.generate(
              5,
              (_) => const Icon(
                Icons.star,
                size: 18,
                color: AppColors.starAmber,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Đánh giá hiện tại',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
        if (subLabel != null && subScore != null) ...[
          const SizedBox(height: 4),
          SubRatingRow(ratings: [(subLabel!, subScore!)]),
        ],
        const SizedBox(height: 10),
        SizedBox(
          height: 144,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: images.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                images[i],
                width: 130,
                height: 144,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              Icons.favorite_border,
              size: 20,
              color: AppColors.textSecondary(context),
            ),
            const SizedBox(width: 4),
            Text(
              '$likes',
              style: TextStyle(color: AppColors.textSecondary(context)),
            ),
            const SizedBox(width: 16),
            Icon(
              Icons.chat_bubble_outline,
              size: 19,
              color: AppColors.textSecondary(context),
            ),
            const SizedBox(width: 4),
            Text(
              '0',
              style: TextStyle(color: AppColors.textSecondary(context)),
            ),
            const SizedBox(width: 16),
            Icon(
              Icons.send_outlined,
              size: 19,
              color: AppColors.textSecondary(context),
            ),
            const Spacer(),
            Icon(
              Icons.bookmark_border,
              size: 21,
              color: AppColors.textSecondary(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  const _SheetActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.screenBg(context),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.textPrimary(context)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedPillPainter extends CustomPainter {
  const _DashedPillPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final next = (dist + 6).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPillPainter oldDelegate) =>
      oldDelegate.color != color;
}
