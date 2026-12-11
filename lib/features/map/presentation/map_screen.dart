import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../explore/application/explore_provider.dart';
import '../../explore/data/explore_models.dart';
import '../../home/application/home_provider.dart';
import '../../home/presentation/home_sections.dart';
import '../../map/data/cached_tile_provider.dart';
import '../../routes/application/route_provider.dart';
import '../../routes/presentation/day_route_overlay.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';

/// Trang chủ / Bản đồ: bản đồ sáng OpenStreetMap, chọn thành phố,
/// tìm địa điểm, chuông, chip Đề xuất/Bạn bè/Sự kiện, bottom sheet
/// "Khuya rồi, ăn gì đây?" & "Điểm đến quanh {city}".
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({
    super.key,
    this.tileProvider,
    this.focusLat,
    this.focusLng,
    this.focusLabel,
  });

  /// Tile provider của bản đồ — điểm chích để test (mặc định
  /// [CachedTileProvider] có cache đĩa + retry, xem
  /// `lib/features/map/data/cached_tile_provider.dart`).
  final TileProvider? tileProvider;

  /// Tọa độ focus khi chỉ đường tới một quán
  /// (`/map?lat=..&lng=..&label=..`): bản đồ mở ngay tại đó, zoom
  /// gần, marker nổi bật + thẻ tóm tắt tên quán. Null = hành vi cũ
  /// theo thành phố đang chọn.
  final double? focusLat;
  final double? focusLng;
  final String? focusLabel;

  bool get hasFocus => focusLat != null && focusLng != null;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _mapController = MapController();
  final _searchCtrl = TextEditingController();
  int _selectedChip = 0; // 0 = Đề xuất (mặc định)
  PlaceSummary? _selectedPlace;
  FriendMapPin? _selectedFriend;
  // Sheet bản đồ kéo được (DraggableScrollableSheet): mặc định chia đôi
  // màn hình (0.5) — nửa trên bản đồ, nửa dưới danh sách. Kéo xuống để
  // xem nhiều bản đồ hơn (0.2), kéo lên để xem nhiều danh sách hơn (0.9).
  // Trước đây sheet chỉ có 2 nấc bật/tắt bằng nút (thu gọn/mở rộng) nên
  // user tưởng bản đồ "không chia đôi" được.
  final _sheetController = DraggableScrollableController();
  static const _sheetSnapSizes = [0.2, 0.5, 0.9];
  // Lỗi tải tile OSM (mất mạng / tile server chặn): hiện banner thử lại.
  bool _tileError = false;
  int _tileKey = 0; // tăng để ép FlutterMap tải lại tile khi bấm Thử lại
  // Lộ trình theo ngày: user chọn trip + ngày ở mục
  // "Lộ trình theo ngày" trong sheet (kéo sheet lên để thấy mục chọn
  // trip + ngày) thì vẽ DayRouteOverlay lên bản đồ. Null = chưa chọn
  // trip nào (không vẽ gì).
  String? _routeTripId;
  int _routeDay = 1;

  static const _cities = ['Hà Nội', 'Đà Lạt', 'Huế', 'Tất cả'];
  static const _filterLabels = ['Đề xuất', 'Bạn bè', 'Sự kiện', 'Tham quan'];
  static const _filterIcons = [
    Icons.explore_outlined,
    Icons.people_outline,
    Icons.celebration_outlined,
    Icons.account_balance_outlined,
  ];

  @override
  void dispose() {
    _mapController.dispose();
    _searchCtrl.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Chỉ đường khi MapScreen đã nằm trong shell: widget được cập nhật
    // tại chỗ nên initialCenter không chạy lại — dời camera thủ công.
    if (widget.hasFocus &&
        (widget.focusLat != oldWidget.focusLat ||
            widget.focusLng != oldWidget.focusLng)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(
            LatLng(widget.focusLat!, widget.focusLng!),
            15.5,
          );
        }
      });
    }
  }

  LatLng _cityCenter(String city) => switch (city) {
    'Đà Lạt' => const LatLng(11.9465, 108.4583),
    'Huế' => const LatLng(16.4637, 107.5909),
    _ => const LatLng(21.0285, 105.8542),
  };

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(exploreProvider);
    final home = ref.watch(homeProvider);
    final myTrips = ref.watch(tripListProvider);
    // khử trùng theo place id — server có thể trả trùng id
    // (hoặc cache gộp), và cùng 1 địa điểm không được hiện 2 lần
    // trong dải điểm đến lẫn mục Tour bên dưới.
    final places = <PlaceSummary>[];
    {
      final seenIds = <String>{};
      for (final p in explore.places) {
        if (_selectedChip == 3 && p.category != 'Tham quan') continue;
        if (seenIds.add(p.id)) places.add(p);
      }
    }
    final showFriends = _selectedChip == 1 || _selectedChip == 0;

    // Đệm đáy sheet phải đủ để nội dung cuối cuộn lên trên thanh pill
    // nav nổi (shell_scaffold.dart: pill cao 64, cách đáy 16, bọc
    // SafeArea(top: false) nên mép trên pill nằm ở
    // bottom 16 + 64 + MediaQuery padding.bottom; cộng thêm 24 khoảng
    // thở) — nếu không chip Ngày 1/2/3, dòng lỗi lộ trình và card điểm
    // đến cuối sheet bị che dưới pill và không bấm được.
    final sheetBottomPadding =
        16.0 + 64.0 + MediaQuery.of(context).padding.bottom + 24.0;
    final sheetContent = Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, sheetBottomPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.muted.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            // Nút mũi tên: sheet đang mở rộng (> 0.7) thì bấm để thu
            // về chỉ còn bản đồ (0.2), còn không thì mở rộng xem danh
            // sách (0.9). Kéo tay cầm cũng đổi được — icon tự đổi theo
            // kích thước sheet hiện tại qua AnimatedBuilder.
            GestureDetector(
              key: const ValueKey('map_sheet_toggle'),
              onTap: () {
                if (!_sheetController.isAttached) return;
                final target =
                    _sheetController.size > 0.7 ? 0.2 : 0.9;
                _sheetController.animateTo(
                  target,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                );
              },
              child: AnimatedBuilder(
                animation: _sheetController,
                builder: (context, _) {
                  final expanded = _sheetController.isAttached &&
                      _sheetController.size > 0.7;
                  return Icon(
                    expanded
                        ? Icons.keyboard_arrow_down
                        : Icons.keyboard_arrow_up,
                    color: AppColors.textSecondary(context),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Hàng chip lọc Đề xuất/Bạn bè/Sự kiện/Tham quan: nằm trong
        // sheet (dưới tay cầm) để kéo theo sheet khi đổi nấc.
        FilterChipRow(
          labels: _filterLabels,
          icons: _filterIcons,
          selectedIndex: _selectedChip,
          onSelected: (i) => setState(() => _selectedChip = i),
        ),
        const SizedBox(height: 10),
        // Home: chuyến đi sắp tới + hoạt động tiếp theo.
        if (home.upcomingTrip != null) ...[
          HomeUpcomingTripCard(trip: home.upcomingTrip!),
          const SizedBox(height: 10),
        ],
        if (home.nextActivity != null &&
            home.nextTripTitle != null) ...[
          HomeNextActivityCard(
            activity: home.nextActivity!,
            tripTitle: home.nextTripTitle!,
          ),
          const SizedBox(height: 14),
        ],
        // Mọi mục dưới đây luôn được build (không còn cổng theo nấc
        // sheet như trước): sheet cao bao nhiêu thì hiện bấy nhiêu,
        // phần còn lại nằm dưới nếp gấp, kéo sheet lên là thấy.
        ...[
          GestureDetector(
            onTap: () => context.push(
              '/foods?tag=${Uri.encodeComponent('Ăn đêm')}',
            ),
            child: Text(
              'Khuya rồi, ăn gì đây?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppFilterChip(
                  icon: LucideIcons.moon,
                  label: 'Ăn đêm',
                  onTap: () => context.push(
                    '/foods?tag=${Uri.encodeComponent('Ăn đêm')}',
                  ),
                ),
                const SizedBox(width: 8),
                AppFilterChip(
                  icon: LucideIcons.coffee,
                  label: 'Đi uống',
                  onTap: () => context.push('/map/explore'),
                ),
                const SizedBox(width: 8),
                AppFilterChip(
                  icon: LucideIcons.sparkles,
                  label: 'Hỏi Grunt',
                  onTap: () => context.go('/chat'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => context.push('/map/explore'),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Điểm đến quanh ${explore.selectedCity}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                CircleIconButton(
                  icon: Icons.arrow_forward,
                  size: 32,
                  onTap: () => context.push('/map/explore'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 204,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: places.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final p = places[i];
                return _PlaceStripCard(
                  place: p,
                  onTap: () => context.push('/place/${p.id}'),
                  onBookmark: () {
                    ref
                        .read(exploreProvider.notifier)
                        .toggleSavePlace(p.id);
                    showTopAppToast(
                      context,
                      p.isSaved ? 'Đã bỏ lưu' : 'Đã thêm',
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          // mục "Đặc sản {city} có gì ngon?" — dùng
          // dữ liệu món ăn sẵn có của explore provider
          // (cùng nguồn với màn Khám phá), chạm để mở
          // chi tiết món ăn.
          if (explore.foods.isNotEmpty) ...[
            GestureDetector(
              onTap: () => context.push('/map/explore'),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Đặc sản ${explore.selectedCity} có gì ngon?',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.arrow_forward,
                    size: 32,
                    onTap: () => context.push('/map/explore'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: explore.foods.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final f = explore.foods[i];
                  return _FoodStripCard(
                    food: f,
                    onTap: () => context.push('/food/${f.id}'),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Tour & hoạt động công khai gần bạn.
          HomeNearbyToursSection(places: places),
          const SizedBox(height: 16),
          // Lộ trình theo ngày: chọn trip + ngày để
          // vẽ tuyến lên bản đồ (nối thẳng các điểm theo thứ tự vì
          // backend chưa có routing thật — xem DayRouteOverlay).
          _DayRouteSection(
            trips: myTrips,
            selectedTripId: _routeTripId,
            selectedDay: _routeDay,
            onSelectTrip: (id) => setState(() {
              _routeTripId = id;
              _routeDay = 1;
            }),
            onSelectDay: (day) => setState(() => _routeDay = day),
            onClear: () => setState(() => _routeTripId = null),
          ),
        ],
      ],
    ),
);
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            key: ValueKey('map_$_tileKey'),
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.hasFocus
                  ? LatLng(widget.focusLat!, widget.focusLng!)
                  : _cityCenter(explore.selectedCity),
              initialZoom: widget.hasFocus ? 15.5 : 12.2,
              onTap: (_, _) => setState(() {
                _selectedPlace = null;
                _selectedFriend = null;
              }),
            ),
            children: [
              TileLayer(
                // {s} = subdomain a/b/c của OSM (giảm tải + tải song song).
                urlTemplate:
                    'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.travelplanner.app',
                // Tile qua CachedTileProvider — cache đĩa 30 ngày /
                // 500 file (mở lại vùng đã xem không gọi mạng) + retry
                // tối đa 3 lần khi tile lỗi. Hết lượt retry thì tile báo
                // lỗi xuống đây -> banner thử lại như trước.
                tileProvider:
                    widget.tileProvider ?? CachedTileProvider(),
                // Trục xuất tile lỗi khỏi ImageCache khi layer bị
                // dispose — mặc định của flutter_map là `none` (không bao
                // giờ trục xuất tile lỗi), nên tile lỗi xong vẫn nằm trong
                // `_pendingImages` của ImageCache: bấm "Thử lại" rebuild
                // lại map cũng chỉ nhận lại completer lỗi cũ, KHÔNG gọi
                // mạng nữa (đã đo: requestCount đứng yên ở 75 sau khi
                // bấm). `dispose` trục xuất tile lỗi khi layer dispose
                // (vd: đổi `_tileKey` lúc thử lại) để map tải lại thật.
                evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                // Tile lỗi (mất mạng/server chặn) -> banner thử lại thay
                // vì để nền xám trơ trọi không báo gì cho user.
                // KHÔNG gọi setState trực tiếp trong callback này
                // tile có thể lỗi ngay trong lúc build frame đầu (vd:
                // mất mạng), gọi setState lúc đó throw "setState()
                // called during build" và banner không bao giờ hiện.
                // Ghi cờ ngay, rebuild banner ở frame sau.
                errorTileCallback: (tile, error, _) {
                  if (!_tileError) {
                    _tileError = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() {});
                    });
                  }
                },
              ),
              MarkerLayer(
                markers: [
                  // Marker quán đang chỉ đường: to + màu nổi bật hơn
                  // marker địa điểm thường.
                  if (widget.hasFocus)
                    Marker(
                      point: LatLng(widget.focusLat!, widget.focusLng!),
                      width: 52,
                      height: 52,
                      child: Container(
                        key: const ValueKey('map_focus_marker'),
                        decoration: BoxDecoration(
                          color: AppColors.accentPink,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: const Icon(
                          Icons.restaurant,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  if (_selectedChip != 1)
                    ...places.map(
                      (p) => Marker(
                        point: LatLng(p.lat, p.lng),
                        width: 38,
                        height: 38,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selectedPlace = p;
                            _selectedFriend = null;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: p.accentColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                              boxShadow: AppColors.cardShadow,
                            ),
                            child: const Icon(
                              Icons.place,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (showFriends)
                    ...explore.friendPins.map(
                      (f) => Marker(
                        point: LatLng(f.lat, f.lng),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selectedFriend = f;
                            _selectedPlace = null;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: f.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                f.initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              // Lộ trình theo ngày: chỉ vẽ khi user đã chọn trip
              // ở mục "Lộ trình theo ngày" trong sheet mở rộng.
              if (_routeTripId != null)
                _DayRouteOverlayLayer(
                  tripId: _routeTripId!,
                  day: _routeDay,
                  mapController: _mapController,
                ),
            ],
          ),

          // Thanh trên cùng: Chọn thành phố + Tìm địa điểm + Chuông
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  PopupMenuButton<String>(
                    initialValue: explore.selectedCity,
                    onSelected: (city) {
                      ref.read(exploreProvider.notifier).selectCity(city);
                      _mapController.move(_cityCenter(city), 12.2);
                    },
                    itemBuilder: (_) => _cities
                        .map((c) => PopupMenuItem(value: c, child: Text(c)))
                        .toList(),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: AppColors.isDark(context)
                            ? null
                            : AppColors.cardShadow,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            explore.selectedCity,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 18,
                            color: AppColors.textPrimary(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: AppColors.isDark(context)
                            ? null
                            : AppColors.cardShadow,
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => ref
                            .read(exploreProvider.notifier)
                            .setSearchQuery(v),
                        decoration: InputDecoration(
                          hintText: 'Tìm địa điểm',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary(context),
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 20,
                            color: AppColors.textSecondary(context),
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(
                    icon: Icons.notifications_outlined,
                    size: 44,
                    onTap: () => context.push('/notifications'),
                  ),
                ],
              ),
            ),
          ),

          // Banner khi tile bản đồ tải lỗi (mất mạng / OSM chặn).
          if (_tileError)
            Positioned(
              left: 16,
              right: 16,
              top: MediaQuery.of(context).padding.top + 66,
              child: Card(
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: AppColors.accentPink,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Không tải được bản đồ. Kiểm tra mạng rồi thử lại.',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          // Trục xuất tile lỗi khỏi ImageCache TRƯỚC
                          // khi rebuild — completer lỗi vẫn nằm trong
                          // `_pendingImages`/`_liveImages` của ImageCache
                          // (flutter_map mặc định không trục xuất, xem
                          // `evictErrorTileStrategy` ở TileLayer trên);
                          // `evict()` của provider là async (microtask)
                          // nên chạy sau lần tải lại đầu tiên — đã đo:
                          // bấm lần 1 không gọi mạng (req đứng yên), bấm
                          // lần 2 mới tải lại. `clear()` +
                          // `clearLiveImages()` chạy đồng bộ nên lần bấm
                          // đầu tiên tải lại thật. Chỉ xóa ảnh đã decode
                          // trong RAM — cache đĩa của tile/ảnh còn nguyên
                          // nên tile đã tải thành công chỉ decode lại,
                          // không gọi mạng.
                          PaintingBinding.instance.imageCache.clear();
                          PaintingBinding.instance.imageCache
                              .clearLiveImages();
                          setState(() {
                            _tileKey++;
                            _tileError = false;
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Thẻ tóm tắt quán đang chỉ đường (focus từ chi tiết quán).
          if (widget.hasFocus &&
              (widget.focusLabel?.isNotEmpty ?? false) &&
              _selectedPlace == null &&
              _selectedFriend == null &&
              !_tileError)
            Positioned(
              left: 16,
              right: 16,
              top: MediaQuery.of(context).padding.top + 66,
              child: Card(
                key: const ValueKey('map_focus_card'),
                elevation: 6,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.accentPink,
                    child: Icon(Icons.restaurant, color: Colors.white),
                  ),
                  title: Text(
                    widget.focusLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('Đang xem vị trí quán trên bản đồ'),
                ),
              ),
            ),

          // Thẻ popup khi chạm marker
          if ((_selectedPlace != null || _selectedFriend != null) &&
              !_tileError)
            Positioned(
              left: 16,
              right: 16,
              top: MediaQuery.of(context).padding.top + 66,
              child: Card(
                elevation: 6,
                child: _selectedPlace != null
                    ? ListTile(
                        title: Text(
                          _selectedPlace!.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${_selectedPlace!.rating} ★ · ${_selectedPlace!.address}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: FilledButton(
                          onPressed: () =>
                              context.push('/place/${_selectedPlace!.id}'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                          child: const Text('Chi tiết'),
                        ),
                      )
                    : ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _selectedFriend!.color,
                          child: Text(
                            _selectedFriend!.initials,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text(
                          _selectedFriend!.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${_selectedFriend!.tripTitle} · ${_selectedFriend!.placeName}',
                        ),
                      ),
              ),
            ),

          // Nút vị trí của tôi: nổi ngay trên mép sheet, tự bám theo
          // khi sheet kéo lên/xuống; mờ dần + không bấm được khi sheet
          // mở rộng (0.9) để khỏi che danh sách.
          AnimatedBuilder(
            animation: _sheetController,
            builder: (context, child) {
              final sheetSize = _sheetController.isAttached
                  ? _sheetController.size
                  : 0.5;
              final visible = sheetSize < 0.6;
              return Positioned(
                right: 16,
                bottom:
                    sheetSize * MediaQuery.sizeOf(context).height + 12,
                child: IgnorePointer(
                  ignoring: !visible,
                  child: AnimatedOpacity(
                    opacity: visible ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: child,
                  ),
                ),
              );
            },
            child: CircleIconButton(
              icon: Icons.my_location,
              size: 42,
              onTap: () => _mapController.move(
                _cityCenter(explore.selectedCity),
                12.5,
              ),
            ),
          ),

          // Bottom sheet kéo được "Khuya rồi, ăn gì đây?" + "Điểm đến
          // quanh Hà Nội": mặc định chia đôi màn hình
          // (0.5) — nửa trên bản đồ, nửa dưới danh sách. Kéo xuống để
          // xem nhiều bản đồ hơn (0.2), kéo lên để xem nhiều danh sách
          // hơn (0.9), có snap ở 3 nấc. Ở nấc cao nhất (0.9) đỉnh sheet
          // còn cách mép trên 10% màn hình nên hàng chip lọc không bao
          // giờ dính sát status bar.
          DraggableScrollableSheet(
            controller: _sheetController,
            initialChildSize: 0.5,
            minChildSize: 0.2,
            maxChildSize: 0.9,
            snap: true,
            snapSizes: _sheetSnapSizes,
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceBg(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  boxShadow: AppColors.isDark(context)
                      ? null
                      : AppColors.navShadow,
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: sheetContent,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlaceStripCard extends StatelessWidget {
  const _PlaceStripCard({
    required this.place,
    required this.onTap,
    required this.onBookmark,
  });

  final PlaceSummary place;
  final VoidCallback onTap;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 162,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                // Chạm ảnh -> xem ảnh toàn màn hình (thẻ địa điểm ở đáy
                // viewer chạm để mở chi tiết); chạm phần còn lại của
                // card vẫn mở chi tiết địa điểm như cũ.
                GestureDetector(
                  onTap: () => openPhotoViewer(
                    context,
                    PhotoViewerArgs(
                      images: [place.image],
                      placeName: place.name,
                      placeAddress: place.address,
                      placeRating: place.rating,
                      placeReviewCount: place.reviewCount,
                      placeThumb: place.image,
                      placeId: place.id,
                    ),
                  ),
                  child: AppImage(path: place.image,
                    width: 162,
                    height: 112,
                    borderRadius: 16,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onBookmark,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg(context)
                            .withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        place.isSaved ? Icons.bookmark : Icons.bookmark_border,
                        size: 18,
                        color: place.isSaved
                            ? AppColors.accentPink
                            : AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              place.originalName ?? place.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 2),
            RatingText(
              rating: place.rating,
              count: formatDotCount(place.reviewCount),
              size: 12.5,
            ),
            const SizedBox(height: 2),
            Text(
              place.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ món ăn ngang trong mục "Đặc sản {city} có gì ngon?"
/// cùng cỡ/kiểu với [_PlaceStripCard], chạm để mở chi tiết món ăn.
class _FoodStripCard extends StatelessWidget {
  const _FoodStripCard({required this.food, required this.onTap});

  final FoodItem food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 162,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppImage(
              path: food.image,
              width: 162,
              height: 112,
              borderRadius: 16,
            ),
            const SizedBox(height: 6),
            Text(
              food.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 2),
            RatingText(
              rating: food.rating,
              count: formatDotCount(food.reviewCount),
              size: 12.5,
            ),
            const SizedBox(height: 2),
            Text(
              food.placeName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lớp vẽ lộ trình ngày lên bản đồ: tải `DayRoute` qua
/// `dayRouteProvider` rồi vẽ [DayRouteOverlay]; khi lộ trình tải xong thì
/// dời camera tới điểm dừng đầu tiên.
class _DayRouteOverlayLayer extends ConsumerWidget {
  const _DayRouteOverlayLayer({
    required this.tripId,
    required this.day,
    required this.mapController,
  });

  final String tripId;
  final int day;
  final MapController mapController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(dayRouteProvider((tripId: tripId, day: day)), (_, next) {
      final route = next.route;
      if (route != null && route.orderedStops.length >= 2) {
        final first = route.orderedStops.first;
        mapController.move(LatLng(first.lat!, first.lng!), 13.0);
      }
    });
    final state = ref.watch(dayRouteProvider((tripId: tripId, day: day)));
    final route = state.route;
    if (route == null || route.orderedStops.length < 2) {
      return const SizedBox.shrink();
    }
    return DayRouteOverlay(route: route);
  }
}

/// Mục "Lộ trình theo ngày" trong sheet mở rộng của tab Bản đồ: user
/// chọn 1 chuyến đi của mình rồi chọn ngày — overlay vẽ tuyến ngày đó
/// lên bản đồ. Chưa chọn trip thì chỉ hiện hướng dẫn + dropdown.
class _DayRouteSection extends ConsumerWidget {
  const _DayRouteSection({
    required this.trips,
    required this.selectedTripId,
    required this.selectedDay,
    required this.onSelectTrip,
    required this.onSelectDay,
    required this.onClear,
  });

  final List<Trip> trips;
  final String? selectedTripId;
  final int selectedDay;
  final ValueChanged<String?> onSelectTrip;
  final ValueChanged<int> onSelectDay;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedTrip = selectedTripId == null
        ? null
        : trips.where((t) => t.id == selectedTripId).firstOrNull;
    final routeState = selectedTripId == null
        ? null
        : ref.watch(
            dayRouteProvider((tripId: selectedTripId!, day: selectedDay)),
          );
    final stopCount = routeState?.route?.orderedStops.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Lộ trình theo ngày',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
            if (selectedTripId != null)
              GestureDetector(
                onTap: onClear,
                child: Text(
                  'Xóa lộ trình',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentPink,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (trips.isEmpty)
          Text(
            'Chưa có chuyến đi nào — tạo chuyến đi trước rồi quay lại xem lộ trình từng ngày trên bản đồ.',
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary(context),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: DropdownButton<String>(
              value: selectedTripId,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              hint: const Text('Chọn chuyến đi'),
              items: trips
                  .map(
                    (t) => DropdownMenuItem(value: t.id, child: Text(t.title)),
                  )
                  .toList(),
              onChanged: onSelectTrip,
            ),
          ),
        if (selectedTrip != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = 1; day <= selectedTrip.dayCount; day++)
                AppFilterChip(
                  label: 'Ngày $day',
                  selected: day == selectedDay,
                  onTap: () => onSelectDay(day),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (routeState?.isLoading == true)
            Text(
              'Đang tải lộ trình...',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            )
          else if (routeState?.error != null)
            Text(
              'Không tải được lộ trình ngày. Thử chọn ngày khác.',
              style: TextStyle(fontSize: 13, color: AppColors.accentPink),
            )
          else if (stopCount != null && stopCount >= 2)
            Text(
              'Ngày $selectedDay: $stopCount điểm dừng có tọa độ — đường '
              'nối thẳng theo thứ tự (chưa có đường đi thật).',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            )
          else if (stopCount != null)
            Text(
              'Ngày $selectedDay chưa đủ điểm có tọa độ để vẽ lộ trình.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
        ],
      ],
    );
  }
}
