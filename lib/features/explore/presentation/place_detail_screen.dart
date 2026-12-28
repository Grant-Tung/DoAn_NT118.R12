import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../../core/config/env_config.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../../shared/widgets/sky_background.dart';
import '../application/explore_provider.dart';
import '../application/location_images_provider.dart';
import '../application/review_provider.dart';
import '../data/explore_models.dart';
import '../../contribution/presentation/place_edit_sheet.dart';
import '../../moderation/presentation/report_sheet.dart';
import '../../trip_detail/presentation/add_to_trip_sheet.dart';

/// Chi tiết địa điểm (ví dụ Hồ Hoàn Kiếm).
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
  // Bản đồ mở sẵn để user thấy map ngay (trước đây thu gọn mặc định nên
  // mục "Bản đồ" chỉ có tiêu đề + chevron, user tưởng map không render).
  bool _showMap = true;
  bool _showPosts = false;
  bool _mapTileError = false;
  int _mapTileKey = 0;

  /// Tên các tour đã lưu (đọc từ `tp_v1_saved`, entry kind 'tour').
  final Set<String> _savedTourNames = {};

  Future<void> _loadSavedTours() async {
    final entries = await LocalDemoStore().readList(
      LocalDemoStore.savedKey,
    );
    if (!mounted) return;
    setState(() {
      _savedTourNames
        ..clear()
        ..addAll([
          for (final e in entries)
            if (e['kind'] == 'tour' && e['name'] is String)
              e['name'] as String,
        ]);
    });
  }

  Future<void> _toggleSavedTour(String name, String image) async {
    final store = LocalDemoStore();
    final id = 'tour:$name';
    final bool nowSaved;
    if (_savedTourNames.contains(name)) {
      await store.removeById(LocalDemoStore.savedKey, id);
      nowSaved = false;
    } else {
      await store.upsert(LocalDemoStore.savedKey, {
        'id': id,
        'kind': 'tour',
        'name': name,
        'image': image,
      });
      nowSaved = true;
    }
    if (!mounted) return;
    setState(() {
      if (nowSaved) {
        _savedTourNames.add(name);
      } else {
        _savedTourNames.remove(name);
      }
    });
    showTopAppToast(context, nowSaved ? 'Đã lưu tour' : 'Đã bỏ lưu tour');
  }

  // Mô tả kiểu Wikipedia cho Hồ Hoàn Kiếm: server chỉ trả
  // một dòng thống kê ("Có trong 154 lịch trình ·...") chứ không có đoạn
  // mô tả, còn mock trả bản tiếng Anh. Hiển thị bản tiếng Việt này cho
  // Hồ Hoàn Kiếm; các địa điểm khác vẫn dùng mô tả từ server.
  // Chỉ gồm sự thật phổ quát theo truyền thuyết Hoàn Kiếm (năm 1428,
  // vua Lê Lợi trả gươm cho Rùa thần; tên cũ Lục Thủy; rùa lớn Cụ Rùa),
  // không bịa số liệu — số lịch trình/rating lấy từ backend.
  static const _hoanKiemDescriptionVi =
      'Hồ Hoàn Kiếm nằm ở trung tâm Hà Nội. Theo truyền thuyết, năm 1428, '
      'sau khi đánh đuổi quân Minh, vua Lê Lợi đi thuyền trên hồ — khi đó '
      'còn gọi là Lục Thủy — thì Rùa thần nổi lên xin lại thanh gươm báu '
      'đã giúp nhà vua thắng trận, và nhà vua đã trả gươm cho Long Vương; '
      'từ đó hồ mang tên Hoàn Kiếm, nghĩa là hồ trả gươm. Trong nhiều thế '
      'kỷ, những con rùa mai mềm khổng lồ sống ở hồ được người Hà Nội gọi '
      'là Cụ Rùa, và mỗi lần rùa nổi lên mặt nước đều được xem là điềm lành.';

  static bool _isHoanKiem(PlaceSummary place) {
    final name = place.name.toLowerCase();
    final original = (place.originalName ?? '').toLowerCase();
    return name.contains('hoan kiem') ||
        name.contains('hoàn kiếm') ||
        original.contains('hoàn kiếm') ||
        place.id == 'hoan-kiem';
  }

  static const _tours = [
    (
      'Thang Long Water Puppet Show Ticket in Hanoi',
      '119.802 VND',
      4.5,
      3300,
      AppImages.hanoiPuppet,
    ),
    (
      'Hanoi Sightseeing Double-Decker Bus Ticket',
      '135.600 VND',
      4.3,
      2500,
      // Tour xe buýt 2 tầng: dùng ảnh phố đường tàu Hà Nội (trước đây dùng
      // nhầm ảnh bà cụ bán hàng hanoiOld — báo cáo).
      AppImages.hanoiTrainStreet,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final c = _scrollCtrl.offset > 50;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
    Future.microtask(
      () => ref.read(placeReviewsProvider.notifier).load(widget.placeId),
    );
    _loadSavedTours();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Ảnh review từ server trả về dạng tương đối "/uploads/..." — nối thêm
  /// API base URL để AppImage tải được. Ảnh local/asset giữ nguyên.
  String _resolvePhotoUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/') && EnvConfig.apiBaseUrl.isNotEmpty) {
      return '${EnvConfig.apiBaseUrl}$url';
    }
    return url;
  }

  /// Mở form viết đánh giá. Kiểm tra eligibility trước: server yêu
  /// cầu đã check-in hoặc đặt hoạt động trước, nếu chưa đủ điều kiện thì
  /// báo rõ lý do và không mở form.
  Future<void> _openReviewForm(BuildContext context, PlaceSummary place) async {
    final check = await ref
        .read(placeReviewsProvider.notifier)
        .checkEligibility(widget.placeId);
    if (!context.mounted) return;
    if (!check.eligible) {
      showTopAppToast(
        context,
        check.reason ?? 'Bạn cần check-in hoặc đặt hoạt động trước',
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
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
        child: _ReviewFormSheet(
          placeId: widget.placeId,
          placeName: place.originalName ?? place.name,
          sampleImages: place.gallery.isNotEmpty
              ? place.gallery
              : [place.image],
        ),
      ),
    );
  }

  void _openSaveOrAddSheet(BuildContext context, PlaceSummary place) {
    final noteCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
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
                    AppStrings.of(context, 'saveOrAdd'),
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
                AppImage(
                  path: place.image,
                  width: 56,
                  height: 56,
                  borderRadius: 12,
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
                    AppStrings.of(context, 'saveReasonHint'),
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _SheetActionTile(
              icon: Icons.add_location_alt_outlined,
              title: AppStrings.of(context, 'addToTrip'),
              subtitle: AppStrings.of(context, 'addToTripSub'),
              onTap: () async {
                Navigator.pop(ctx);
                final added = await showAddToTripSheet(
                  context,
                  ref,
                  title: place.name,
                  category: place.category,
                );
                if (added && context.mounted) {
                  showTopAppToast(context, 'Đã thêm');
                }
              },
            ),
            const SizedBox(height: 10),
            _SheetActionTile(
              icon: place.isSaved ? Icons.bookmark : Icons.bookmark_border,
              title: AppStrings.of(context, 'savePlace'),
              subtitle: AppStrings.of(context, 'savePlaceSub'),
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
        appBar: AppBar(title: Text(AppStrings.of(context, 'placeDetailTitle'))),
        body: Center(child: Text(AppStrings.of(context, 'placeNotFound'))),
      );
    }

    // Ảnh địa điểm từ server (/location-images) ưu tiên hơn gallery cục
    // bộ; server chưa trả ảnh thì giữ gallery cũ.
    final serverImages = ref.watch(locationImagesProvider(place.id));
    final gallery = serverImages.images.isNotEmpty
        ? serverImages.images.map((i) => _resolvePhotoUrl(i.url)).toList()
        : (place.gallery.isNotEmpty ? place.gallery : [place.image]);
    final reviewState = ref.watch(placeReviewsProvider);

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
                      icon: place.isSaved
                          ? Icons.favorite
                          : Icons.favorite_border,
                      iconColor: place.isSaved ? AppColors.accentPink : null,
                      onTap: () {
                        final wasSaved = place.isSaved;
                        ref
                            .read(exploreProvider.notifier)
                            .toggleSavePlace(place.id);
                        showTopAppToast(
                          context,
                          wasSaved
                              ? 'Đã bỏ khỏi yêu thích'
                              : 'Đã lưu vào yêu thích',
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    CircleIconButton(
                      icon: Icons.send_outlined,
                      onTap: () =>
                          showTopAppToast(context, 'Đã sao chép liên kết'),
                    ),
                    const SizedBox(width: 6),
                    // báo cáo địa điểm vi phạm.
                    CircleIconButton(
                      icon: Icons.flag_outlined,
                      onTap: () => showReportSheet(
                        context,
                        ref,
                        targetType: 'place',
                        targetId: place.id,
                        targetLabel: place.name,
                      ),
                    ),
                    const SizedBox(width: 6),
                    CircleIconButton(
                      icon: Icons.location_on_outlined,
                      // Không có url_launcher trong app: sao chép link chỉ
                      // đường Google Maps (có lat/lng thật của địa điểm)
                      // để người dùng mở trong trình duyệt.
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(
                            text:
                                'https://www.google.com/maps/dir/?api=1&destination=${place.lat},${place.lng}',
                          ),
                        );
                        showTopAppToast(
                          context,
                          'Đã sao chép liên kết chỉ đường',
                        );
                      },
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
                              '${AppStrings.of(context, 'originalName')}: ${place.originalName}',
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
                              AppStrings.of(context, 'inItineraries').replaceFirst('{n}', '${place.itineraryCount}'),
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
                        onTap: () =>
                            setState(() => _expandedDesc = !_expandedDesc),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppStrings.of(context, 'seeDetails'),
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
                      // Thư viện ảnh ngang
                      SizedBox(
                        height: 176,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: gallery.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) => GestureDetector(
                            onTap: () => openPhotoViewer(
                              context,
                              PhotoViewerArgs(
                                images: gallery,
                                initialIndex: i,
                                placeName: place.name,
                                placeAddress: place.address,
                                placeRating: place.rating,
                                placeReviewCount: place.reviewCount,
                                placeThumb: place.image,
                                placeId: place.id,
                              ),
                            ),
                            child: AppImage(
                              path: gallery[i],
                              width: i == 0 ? 270 : 180,
                              height: 176,
                              borderRadius: 16,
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
                              _isHoanKiem(place)
                                  ? _hoanKiemDescriptionVi
                                  : place.description,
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
                          onPressed: () => showPlaceEditSheet(
                            context,
                            ref,
                            placeId: place.id,
                            placeName: place.name,
                          ),
                          icon: const Icon(
                            Icons.edit_location_alt_outlined,
                            size: 18,
                          ),
                          label: Text(AppStrings.of(context, 'reportWrongInfo')),
                        ),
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
                          label: Text(_expandedDesc
                              ? AppStrings.of(context, 'showLess')
                              : AppStrings.of(context, 'showMore')),
                        ),
                      ),
                      // Hai mục thu gọn: Bản đồ & Bài viết
                      _CollapsibleTile(
                        icon: Icons.map_outlined,
                        title: AppStrings.of(context, 'navMap'),
                        expanded: _showMap,
                        onTap: () => setState(() => _showMap = !_showMap),
                        child: SizedBox(
                          height: 160,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                FlutterMap(
                                  key: ValueKey('place_map_$_mapTileKey'),
                                  options: MapOptions(
                                    initialCenter: LatLng(place.lat, place.lng),
                                    initialZoom: 15,
                                  ),
                                  children: [
                                    TileLayer(
                                      urlTemplate:
                                          'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                                      userAgentPackageName:
                                          'com.travelplanner.app',
                                      errorTileCallback: (tile, error, _) {
                                        if (!_mapTileError && mounted) {
                                          setState(
                                            () => _mapTileError = true,
                                          );
                                        }
                                      },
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
                                if (_mapTileError)
                                  Container(
                                    color: AppColors.cardBg(
                                      context,
                                    ).withValues(alpha: 0.92),
                                    alignment: Alignment.center,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          AppStrings.of(context, 'mapLoadError'),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        FilledButton(
                                          onPressed: () => setState(() {
                                            _mapTileKey++;
                                            _mapTileError = false;
                                          }),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 6,
                                                ),
                                          ),
                                          child: Text(AppStrings.of(context, 'retry')),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _CollapsibleTile(
                        icon: Icons.article_outlined,
                        title: AppStrings.of(context, 'postsSection'),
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
                      // Tour & Hoạt động
                      Text(
                        AppStrings.of(context, 'toursActivities'),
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
                              onTap: () => context.push('/suggestions'),
                              child: SizedBox(
                                width: 192,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Stack(
                                      children: [
                                        AppImage(
                                          path: t.$5,
                                          width: 192,
                                          height: 152,
                                          borderRadius: 16,
                                        ),
                                        Positioned(
                                          top: 8,
                                          right: 8,
                                          child: GestureDetector(
                                            // Lưu tour vào tp_v1_saved, tắt/mở
                                            // lại app vẫn còn trạng thái.
                                            onTap: () =>
                                                _toggleSavedTour(t.$1, t.$5),
                                            child: Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: AppColors.cardBg(context)
                                                    .withValues(alpha: 0.9),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                _savedTourNames.contains(t.$1)
                                                    ? Icons.bookmark
                                                    : Icons.bookmark_border,
                                                size: 18,
                                                color:
                                                    _savedTourNames.contains(
                                                      t.$1,
                                                    )
                                                    ? AppColors.accentPink
                                                    : AppColors.textPrimary(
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
                      // Nút Check-in viền đứt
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
                      // Đánh giá: mẫu + của mình (lưu local tp_v1_reviews).
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              AppStrings.of(context, 'reviews'),
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('write_review_button'),
                            onPressed: () => _openReviewForm(context, place),
                            icon: const Icon(
                              Icons.rate_review_outlined,
                              size: 18,
                            ),
                            label: Text(AppStrings.of(context, 'writeReview')),
                          ),
                        ],
                      ),
                      if (reviewState.reviews.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              size: 18,
                              color: AppColors.starAmber,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Điểm trung bình '
                                '${reviewState.averageScore.toStringAsFixed(1).replaceAll('.', ',')}'
                                ' · ${reviewState.reviewCount} đánh giá',
                                key: const ValueKey('review_summary'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (reviewState.isLoading && reviewState.reviews.isEmpty)
                        const Center(child: CircularProgressIndicator())
                      else if (reviewState.error != null &&
                          reviewState.reviews.isEmpty)
                        Column(
                          children: [
                            Text(
                              reviewState.error!,
                              style: TextStyle(
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () => ref
                                  .read(placeReviewsProvider.notifier)
                                  .load(widget.placeId),
                              child: Text(AppStrings.of(context, 'retry')),
                            ),
                          ],
                        )
                      else if (reviewState.reviews.isEmpty)
                        Text(
                          AppStrings.of(context, 'noReviewsYet'),
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary(context),
                          ),
                        )
                      else
                        ...reviewState.reviews.map((r) {
                          final avatarColors = const [
                            Color(0xFF8B5CF6),
                            Color(0xFF22A06B),
                            Color(0xFF0EA5E9),
                            Color(0xFFF59E0B),
                            Color(0xFFE5484D),
                          ];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: _ReviewBlock(
                              author: r.authorName,
                              authorHandle: r.authorHandle,
                              avatarPath: r.avatarPath,
                              avatarColor:
                                  avatarColors[r.authorName.hashCode.abs() %
                                      avatarColors.length],
                              time: r.timeLabel,
                              place: place,
                              text: r.text,
                              stars: r.overallScore,
                              subLabel: r.scores.containsKey('space')
                                  ? AppStrings.of(context, 'aspectSpace')
                                  : null,
                              subScore: r.scores['space'],
                              likes: r.helpfulCount,
                              images: r.photoUrls
                                  .map(_resolvePhotoUrl)
                                  .toList(),
                              onDelete: r.isMine
                                  ? () async {
                                      final error = await ref
                                          .read(placeReviewsProvider.notifier)
                                          .deleteReview(r.id);
                                      if (!context.mounted) return;
                                      showTopAppToast(
                                        context,
                                        error ?? 'Đã xóa đánh giá',
                                      );
                                    }
                                  : null,
                            ),
                          );
                        }),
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

/// Form viết đánh giá: chấm sao 1–5 (bắt buộc) + nhận xét + tối đa 3 ảnh
/// (ảnh mẫu trong app hoặc chọn từ thư viện). Lưu local ở
/// `tp_v1_reviews` gắn placeId, hiện ngay trong chi tiết địa điểm và tab
/// Đánh giá ở Profile.
class _ReviewFormSheet extends ConsumerStatefulWidget {
  const _ReviewFormSheet({
    required this.placeId,
    required this.placeName,
    required this.sampleImages,
  });

  final String placeId;
  final String placeName;

  /// Ảnh của địa điểm, đưa lên đầu lưới ảnh mẫu cho khớp nội dung.
  final List<String> sampleImages;

  @override
  ConsumerState<_ReviewFormSheet> createState() => _ReviewFormSheetState();
}

class _ReviewFormSheetState extends ConsumerState<_ReviewFormSheet> {
  static const _starLabels = [
    'Chạm để chấm sao',
    'Chưa tốt',
    'Tạm được',
    'Ổn',
    'Tốt',
    'Tuyệt vời!',
  ];

  /// Ảnh mẫu bổ sung ngoài ảnh địa điểm.
  static const _extraSamples = [
    AppImages.hanoiLake,
    AppImages.hanoiOld,
    AppImages.hoiAnLanterns,
    AppImages.hueTemple,
    AppImages.daNangBeach,
    AppImages.saPaTerraces,
    AppImages.halong,
    AppImages.coffee,
  ];

  int _stars = 0;
  final _textCtrl = TextEditingController();
  final List<XFile> _photos = [];
  final List<String> _samplePhotos = [];

  int get _photoCount => _photos.length + _samplePhotos.length;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await ImagePicker().pickMultiImage(maxWidth: 1600);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _photos.addAll(picked.take(3 - _photoCount));
      });
    } catch (_) {
      if (!mounted) return;
      showTopAppToast(
        context,
        'Không mở được thư viện ảnh, bạn thử ảnh mẫu nhé',
      );
    }
  }

  Future<void> _pickSamplePhotos() async {
    final pool = <String>{...widget.sampleImages, ..._extraSamples}.toList();
    final selected = <String>{..._samplePhotos};
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ảnh mẫu trong app',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Chạm để chọn tối đa ${3 - _photos.length} ảnh',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: pool.length,
                  itemBuilder: (ctx, i) {
                    final path = pool[i];
                    final isSelected = selected.contains(path);
                    return GestureDetector(
                      key: ValueKey('review_sample_photo_$i'),
                      onTap: () => setSheetState(() {
                        if (isSelected) {
                          selected.remove(path);
                        } else if (selected.length < 3 - _photos.length) {
                          selected.add(path);
                        }
                      }),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(path: path, borderRadius: 12),
                          if (isSelected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryFilled,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('review_sample_confirm'),
                onPressed: () => Navigator.pop(ctx, selected.toList()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  selected.isEmpty ? 'Xong' : 'Thêm ${selected.length} ảnh',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _samplePhotos
        ..clear()
        ..addAll(picked);
    });
  }

  Widget _photoThumb(String path, VoidCallback onRemove) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppImage(path: path, width: 72, height: 72, borderRadius: 12),
        Positioned(
          top: -6,
          right: -6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border(context)),
              ),
              child: const Icon(Icons.close, size: 14),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final submitting = ref.watch(placeReviewsProvider).submitting;
    return SingleChildScrollView(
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
                  AppStrings.of(context, 'writeReview'),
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
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            widget.placeName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                InkWell(
                  key: ValueKey('review_star_$i'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _stars = i),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      i <= _stars ? Icons.star : Icons.star_border,
                      size: 38,
                      color: AppColors.starAmber,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _starLabels[_stars],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          if (_stars == 0) ...[
            const SizedBox(height: 4),
            Text(
              'Hãy chấm sao trước khi gửi đánh giá',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('review_text_field'),
            controller: _textCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: AppStrings.of(context, 'reviewCommentLabel'),
              hintText: AppStrings.of(context, 'reviewCommentHint'),
            ),
          ),
          const SizedBox(height: 12),
          if (_photoCount > 0) ...[
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final path in _samplePhotos)
                  _photoThumb(
                    path,
                    () => setState(() => _samplePhotos.remove(path)),
                  ),
                for (final photo in _photos)
                  _photoThumb(
                    photo.path,
                    () => setState(() => _photos.remove(photo)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('review_pick_sample'),
                onPressed: _photoCount >= 3 ? null : _pickSamplePhotos,
                icon: const Icon(Icons.collections_outlined, size: 18),
                label: Text('Ảnh mẫu ($_photoCount/3)'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('review_pick_gallery'),
                onPressed: _photoCount >= 3 ? null : _pickFromGallery,
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: const Text('Thư viện'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('review_submit'),
              onPressed: submitting || _stars == 0
                  ? null
                  : () async {
                      final error = await ref
                          .read(placeReviewsProvider.notifier)
                          .submit(
                            placeId: widget.placeId,
                            placeName: widget.placeName,
                            scores: {'overall': _stars},
                            text: _textCtrl.text.trim(),
                            photos: List.of(_photos),
                            samplePhotoPaths: List.of(_samplePhotos),
                          );
                      if (!context.mounted) return;
                      if (error != null) {
                        showTopAppToast(context, error);
                      } else {
                        Navigator.pop(context);
                        showTopAppToast(context, 'Đã gửi đánh giá');
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentPink,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                submitting ? 'Đang gửi...' : 'Gửi đánh giá',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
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
    this.authorHandle = '',
    this.avatarPath = '',
    required this.avatarColor,
    required this.time,
    required this.place,
    required this.text,
    required this.stars,
    required this.likes,
    required this.images,
    this.subLabel,
    this.subScore,
    this.onDelete,
  });

  final String author;
  final String authorHandle;
  final String avatarPath;
  final Color avatarColor;
  final String time;
  final PlaceSummary place;
  final String text;
  final int stars;
  final int likes;
  final List<String> images;
  final String? subLabel;
  final int? subScore;

  /// Chỉ có ở đánh giá của mình: nút xóa đánh giá.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppAvatar(
              name: author,
              imagePath: avatarPath.isEmpty ? null : avatarPath,
              color: avatarColor,
              radius: 21,
            ),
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
                    authorHandle.isEmpty ? time : '$authorHandle · $time',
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
            if (onDelete != null)
              IconButton(
                key: const ValueKey('delete_my_review'),
                tooltip: 'Xóa đánh giá',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.textSecondary(context),
                ),
              )
            else ...[
              const Icon(Icons.info_outline, size: 20, color: AppColors.muted),
              const SizedBox(width: 10),
              const Icon(Icons.more_horiz, size: 20, color: AppColors.muted),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(
              Icons.location_on,
              size: 15,
              color: AppColors.accentPink,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                '${place.name}  ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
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
              (i) => Icon(
                i < stars ? Icons.star : Icons.star_border,
                size: 18,
                color: AppColors.starAmber,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$stars/5',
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
        if (images.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 144,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => AppImage(
                path: images[i],
                width: 130,
                height: 144,
                borderRadius: 12,
              ),
            ),
          ),
        ],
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
            Icon(Icons.chevron_right, color: AppColors.textSecondary(context)),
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
