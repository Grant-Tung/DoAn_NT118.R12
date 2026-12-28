import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../explore/application/explore_provider.dart';
import '../../explore/application/saved_food.dart';
import '../../explore/data/explore_models.dart';
import '../../explore/data/mock_catalog.dart';
import '../../map/data/cached_tile_provider.dart';
import '../../saved_items/application/saved_items_provider.dart';
import '../../trip_detail/presentation/add_to_trip_sheet.dart';

/// Deep link chỉ đường của Google Maps tới một tọa độ: app chỉ gợi ý
/// và chọn điểm đến, phần dẫn đường bàn giao cho Google Maps mở bên
/// ngoài, không tự vẽ tuyến trong app.
Uri mapDirectionsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');

/// Bản đồ là chính, app là phụ: bản đồ chiếm toàn màn hình, chọn
/// thành phố + tìm địa điểm ở header, hàng chip lọc nhanh
/// (Quán ăn/Ăn đêm/Cà phê/Điểm tham quan) lọc ghim, sheet đáy chỉ là
/// dải peek kéo lên xem "Gợi ý gần đây". Chạm ghim hiện thẻ nhỏ có
/// nút Chỉ đường mở Google Maps.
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

  /// Chip lọc đang chọn: null = hiện tất cả ghim/gợi ý của thành phố.
  /// Bấm lại chip đang chọn để bỏ lọc.
  int? _filterChip;

  // Mục đang hiện thẻ nhỏ phía trên thanh điều hướng: chạm ghim trên
  // bản đồ hoặc chọn từ danh sách Đã lưu.
  _MapItem? _summaryItem;

  /// Kích thước sheet gợi ý ngay trước khi thẻ địa điểm hiện. Khi thẻ
  /// đang hiện, sheet được gỡ khỏi cây widget để danh sách gợi ý
  /// không lộ dở dang phía sau thẻ/thanh điều hướng; đóng thẻ thì
  /// sheet trở lại đúng kích thước này.
  double _sheetSizeBeforeSummary = 0.2;

  // Sheet gợi ý kéo được: mặc định chỉ là dải peek ở đáy để bản đồ
  // chiếm gần hết màn hình, kéo lên xem danh sách gợi ý.
  final _sheetController = DraggableScrollableController();

  /// Nấc thấp nhất của sheet (peek), tính theo chiều cao màn: đủ
  /// cho tay cầm + tiêu đề + trọn dòng gợi ý đầu tiên nằm phía trên
  /// thanh điều hướng nổi (pill cách đáy 16, cao 64, cộng safe
  /// area), không lộ mô tả dòng gợi ý bị pill che dở dang. Sheet
  /// không bao giờ ở dưới nấc này — kéo xuống hết cỡ cũng chỉ về
  /// peek. 10 đệm trên + 36 tay cầm + 4 khoảng + 66 dòng gợi ý
  /// (ảnh 52 + đệm dọc 14) + 12 khoảng thở + vùng pill.
  double get _sheetPeekSize {
    // View thay vì MediaQuery: getter còn được gọi từ listener/
    // timer của sheet, ngoài pha build.
    final view = View.of(context);
    final height = view.physicalSize.height / view.devicePixelRatio;
    final bottomPadding = view.padding.bottom / view.devicePixelRatio;
    final peekPx =
        10.0 + 36.0 + 4.0 + 66.0 + 12.0 + 16.0 + 64.0 + bottomPadding;
    return (peekPx / height).clamp(0.2, 0.5);
  }

  /// Hẹn giờ kéo sheet về peek nếu nó lỡ tụt dưới nấc thấp nhất
  /// (vuốt mạnh/chạm liên tục trên máy thật từng làm sheet biến mất
  /// hẳn, không còn tay cầm để mở lại).
  Timer? _sheetPeekGuardTimer;
  // Lỗi tải tile OSM (mất mạng / tile server chặn): hiện banner thử lại.
  bool _tileError = false;
  int _tileKey = 0; // tăng để ép FlutterMap tải lại tile khi bấm Thử lại

  static const _cities = ['Hà Nội', 'Đà Lạt', 'Huế', 'Tất cả'];
  // Key dịch cho 4 chip lọc (thứ tự khớp logic lọc theo index).
  static const _filterLabelKeys = [
    'restaurants',
    'nightFood',
    'coffeeLabel',
    'sightsLabel',
  ];
  static const _filterIcons = [
    Icons.restaurant_outlined,
    Icons.nightlife_outlined,
    Icons.coffee_outlined,
    Icons.account_balance_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_guardSheetPeek);
  }

  /// Chốt chặn peek: nếu kích thước sheet tụt dưới nấc thấp nhất và
  /// vẫn ở đó sau một nhịp ngắn (không phải nảy đàn hồi lúc đang kéo)
  /// thì tự kéo về peek để tay cầm luôn còn nhìn thấy/kéo được.
  void _guardSheetPeek() {
    if (!_sheetController.isAttached) return;
    if (_sheetController.size >= _sheetPeekSize - 0.01) {
      _sheetPeekGuardTimer?.cancel();
      _sheetPeekGuardTimer = null;
      return;
    }
    _sheetPeekGuardTimer ??= Timer(const Duration(milliseconds: 350), () {
      _sheetPeekGuardTimer = null;
      if (!mounted || !_sheetController.isAttached) return;
      if (_sheetController.size < _sheetPeekSize - 0.01) {
        _sheetController.animateTo(
          _sheetPeekSize,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  /// Chạm tay cầm/mũi tên: đang ở peek thì mở nửa màn hình, đang mở
  /// rộng hết cỡ thì thu về peek, còn lại mở rộng xem gợi ý.
  void _toggleSheet() {
    if (!_sheetController.isAttached) return;
    final size = _sheetController.size;
    final peek = _sheetPeekSize;
    final target = size > 0.7
        ? peek
        : (size <= peek + 0.01 ? (peek < 0.45 ? 0.5 : 0.85) : 0.85);
    _sheetController.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _sheetPeekGuardTimer?.cancel();
    _sheetController.removeListener(_guardSheetPeek);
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
          _mapController.move(LatLng(widget.focusLat!, widget.focusLng!), 15.5);
        }
      });
    }
  }

  LatLng _cityCenter(String city) => switch (city) {
    'Đà Lạt' => const LatLng(11.9465, 108.4583),
    'Huế' => const LatLng(16.4637, 107.5909),
    _ => const LatLng(21.0285, 105.8542),
  };

  /// Chọn một mục (ghim hoặc đã lưu): bay tới ghim ở zoom gần và
  /// hiện thẻ nhỏ phía trên thanh điều hướng. Sheet gợi ý được ẩn
  /// hẳn trong lúc thẻ hiện (xem [_sheetSizeBeforeSummary]) để
  /// danh sách gợi ý không bị thẻ/thanh điều hướng che dở dang.
  void _showSummary(_MapItem item, {bool moveCamera = true}) {
    if (_summaryItem == null && _sheetController.isAttached) {
      _sheetSizeBeforeSummary = _sheetController.size.clamp(
        _sheetPeekSize,
        0.85,
      );
    }
    setState(() => _summaryItem = item);
    if (moveCamera) {
      _mapController.move(LatLng(item.lat, item.lng), 15.5);
    }
  }

  /// Đóng thẻ địa điểm: sheet gợi ý hiện lại ở kích thước trước khi
  /// thẻ mở (peek nếu trước đó chưa kéo sheet lên).
  void _closeSummary() {
    if (_summaryItem == null) return;
    setState(() => _summaryItem = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_sheetController.isAttached) return;
      if ((_sheetController.size - _sheetSizeBeforeSummary).abs() > 0.01) {
        _sheetController.animateTo(
          _sheetSizeBeforeSummary,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  /// Mở Google Maps bên ngoài để chỉ đường tới mục đang chọn.
  Future<void> _openDirections(_MapItem item) async {
    final opened = await launchUrl(
      mapDirectionsUri(item.lat, item.lng),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      showTopAppToast(context, 'Không mở được Google Maps');
    }
  }

  /// Mở sheet danh sách đã lưu (lọc Tất cả / Địa điểm / Quán ăn).
  /// Chạm một mục -> đóng sheet, bay tới ghim + hiện thẻ nhỏ.
  void _openSavedSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppColors.sheetTopRadius),
        ),
      ),
      builder: (sheetCtx) => _SavedItemsSheet(
        onSelect: (item) {
          Navigator.of(sheetCtx).pop();
          _showSummary(item);
        },
      ),
    );
  }

  /// Ghim + gợi ý theo chip đang chọn, lấy từ dữ liệu thành phố hiện
  /// tại (MockCatalog qua exploreProvider): Quán ăn = mọi quán,
  /// Ăn đêm/Cà phê = quán có nhãn tương ứng, Điểm tham quan = địa
  /// điểm. Không chọn chip thì trộn cả quán lẫn địa điểm.
  List<_MapItem> _filteredItems(ExploreState explore) {
    final q = explore.searchQuery.trim().toLowerCase();
    bool matchesFood(FoodItem f) {
      if (q.isEmpty) return true;
      return f.name.toLowerCase().contains(q) ||
          f.placeName.toLowerCase().contains(q) ||
          f.address.toLowerCase().contains(q) ||
          f.tags.any((t) => t.toLowerCase().contains(q));
    }

    bool matchesPlace(PlaceSummary p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          (p.originalName?.toLowerCase().contains(q) ?? false) ||
          p.address.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }

    final places = <_MapItem>[];
    final seenPlaceIds = <String>{};
    for (final p in explore.places) {
      if (!matchesPlace(p)) continue;
      if (seenPlaceIds.add(p.id)) places.add(_MapItem.fromPlace(p));
    }
    final foods = <_MapItem>[];
    final seenFoodIds = <String>{};
    for (final f in explore.foods) {
      if (f.lat == 0 && f.lng == 0) continue;
      if (!matchesFood(f)) continue;
      if (seenFoodIds.add(f.id)) foods.add(_MapItem.fromFood(f));
    }
    List<_MapItem> byTag(String tag) => [
      for (final f in explore.foods)
        if (f.tags.contains(tag) &&
            !(f.lat == 0 && f.lng == 0) &&
            matchesFood(f))
          _MapItem.fromFood(f),
    ];
    return switch (_filterChip) {
      0 => foods,
      1 => byTag('Ăn đêm'),
      2 => byTag('Cà phê'),
      3 => places,
      _ => [...foods, ...places],
    };
  }

  /// Ghim đã lưu nằm ngoài danh sách đang lọc (khác thành phố) chỉ
  /// hiện khi khớp chip lọc + từ khóa tìm kiếm như danh sách gợi
  /// ý: đang lọc Điểm tham quan / tìm từ không khớp thì ghim quán
  /// yêu thích không được lộ trên bản đồ.
  bool _savedPinMatchesFilter(_MapItem item, ExploreState explore) {
    final q = explore.searchQuery.trim().toLowerCase();
    final matchesQuery =
        q.isEmpty ||
        item.name.toLowerCase().contains(q) ||
        item.subtitle.toLowerCase().contains(q) ||
        item.tags.any((t) => t.toLowerCase().contains(q));
    if (!matchesQuery) return false;
    return switch (_filterChip) {
      0 => item.isFood,
      1 => item.isFood && item.tags.contains('Ăn đêm'),
      2 => item.isFood && item.tags.contains('Cà phê'),
      3 => !item.isFood,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(exploreProvider);
    final savedState = ref.watch(savedItemsProvider);
    // Danh sách đã lưu thật: entry của savedItemsProvider (gồm quán
    // trong tp_v1_saved + mục mẫu đã lưu) tra sang MockCatalog, cộng
    // địa điểm vừa bookmark trong phiên (explore isSaved). Badge và
    // ghim hồng đều đếm/vẽ từ danh sách này.
    final savedItems = _resolveSavedItems(
      savedState.entries.map((e) => e.placeId),
      explore.places,
    );
    final savedIds = savedItems.map((e) => e.id).toSet();
    final items = _filteredItems(explore);
    final itemIds = items.map((e) => e.id).toSet();
    // Danh sách gợi ý trong sheet theo chip lọc (tối đa 25 mục).
    final suggestions = items.take(25).toList();

    // Đệm đáy sheet phải đủ để gợi ý cuối cuộn lên trên thanh pill
    // nav nổi (pill cao 64, cách đáy 16 + đệm hệ thống, cộng 24
    // khoảng thở) — nếu không gợi ý cuối bị che dưới pill.
    final sheetBottomPadding =
        16.0 + 64.0 + MediaQuery.of(context).padding.bottom + 24.0;
    // Nội dung sheet theo trạng thái mở: ở peek chỉ hiện dòng gợi ý
    // đầu tiên (nằm trọn trên pill nav), các dòng còn lại hiện khi
    // sheet mở rộng để không lộ chữ bị pill che dở dang.
    Widget buildSheetContent({required bool showAllSuggestions}) => Padding(
      padding: EdgeInsets.fromLTRB(16, 10, 16, sheetBottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Hàng tay cầm của sheet: luôn nằm ở đỉnh sheet nên kể cả khi
          // sheet thu về peek tay cầm + tiêu đề vẫn hiện rõ phía trên
          // thanh điều hướng nổi. Chạm vào hàng này mở/thu sheet, kéo
          // lên/xuống cũng đổi nấc (kéo xuống chỉ về peek).
          GestureDetector(
            key: const ValueKey('map_sheet_handle'),
            behavior: HitTestBehavior.opaque,
            onTap: _toggleSheet,
            child: SizedBox(
              height: 36,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: 0,
                    right: 72,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppStrings.of(context, 'nearbySuggestions'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.muted.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      key: const ValueKey('map_sheet_toggle'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleSheet,
                      child: AnimatedBuilder(
                        animation: _sheetController,
                        builder: (context, _) {
                          final expanded =
                              _sheetController.isAttached &&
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
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (suggestions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Chưa có gợi ý nào cho mục này ở ${explore.selectedCity}.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            )
          else ...[
            _SuggestionRow(
              item: suggestions.first,
              onTap: () => _showSummary(suggestions.first),
            ),
            if (showAllSuggestions)
              for (final item in suggestions.skip(1))
                _SuggestionRow(item: item, onTap: () => _showSummary(item)),
          ],
        ],
      ),
    );
    // Nền fallback của bản đồ khi tile OSM chưa tải/mất mạng: xanh
    // nhạt ban ngày, xanh đậm ban đêm — không khung lỗi đỏ/xám.
    final mapFallbackBg = AppColors.isDark(context)
        ? const Color(0xFF132038)
        : const Color(0xFFE8F0F8);
    final topPadding = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: mapFallbackBg,
      body: Stack(
        children: [
          FlutterMap(
            key: ValueKey('map_$_tileKey'),
            mapController: _mapController,
            options: MapOptions(
              backgroundColor: mapFallbackBg,
              initialCenter: widget.hasFocus
                  ? LatLng(widget.focusLat!, widget.focusLng!)
                  : _cityCenter(explore.selectedCity),
              initialZoom: widget.hasFocus ? 15.5 : 12.2,
              // Chạm bản đồ chỉ đóng thẻ nhỏ, không ẩn sheet. Nếu sheet
              // lỡ tụt dưới peek thì chạm bản đồ cũng kéo nó về peek.
              onTap: (_, _) {
                _closeSummary();
                if (_sheetController.isAttached &&
                    _sheetController.size < _sheetPeekSize - 0.01) {
                  _sheetController.animateTo(
                    _sheetPeekSize,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
            ),
            children: [
              TileLayer(
                // {s} = subdomain a/b/c của OSM (giảm tải + tải song song).
                urlTemplate:
                    'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.travelplanner.app',
                // Tile qua CachedTileProvider — cache đĩa 30 ngày /
                // 500 file + retry tối đa 3 lần khi tile lỗi.
                tileProvider: widget.tileProvider ?? CachedTileProvider(),
                evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                // Tile lỗi (mất mạng/server chặn) -> banner thử lại.
                // KHÔNG gọi setState trực tiếp trong callback này:
                // tile có thể lỗi ngay trong lúc build frame đầu.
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
                  // Marker quán đang chỉ đường: to + màu nổi bật hơn.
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
                  // Ghim theo chip lọc: quán tròn xanh kèm icon quán,
                  // địa điểm tròn xanh icon ghim; đã lưu là giọt nước
                  // hồng kèm tim trắng để phân biệt rõ.
                  ...items.map((item) {
                    final saved = savedIds.contains(item.id);
                    return Marker(
                      point: LatLng(item.lat, item.lng),
                      width: saved ? 46 : 38,
                      height: saved ? 46 : 38,
                      child: GestureDetector(
                        onTap: () => _showSummary(item),
                        child: saved
                            ? _SavedPin(
                                key: ValueKey('map_saved_pin_${item.id}'),
                              )
                            : _ItemPin(
                                key: ValueKey(
                                  item.isFood
                                      ? 'map_food_pin_${item.id}'
                                      : 'map_place_pin_${item.id}',
                                ),
                                icon: item.isFood
                                    ? Icons.restaurant
                                    : Icons.place,
                              ),
                      ),
                    );
                  }),
                  // Ghim hồng cho mục đã lưu không nằm trong danh sách
                  // đang lọc (quán/địa điểm thành phố khác) để chạm
                  // Đã lưu bay tới là thấy ghim ngay — nhưng vẫn phải
                  // khớp chip lọc + từ khóa như danh sách gợi ý.
                  ...savedItems
                      .where(
                        (e) =>
                            !itemIds.contains(e.id) &&
                            _savedPinMatchesFilter(e, explore),
                      )
                      .map(
                        (e) => Marker(
                          point: LatLng(e.lat, e.lng),
                          width: 46,
                          height: 46,
                          child: GestureDetector(
                            onTap: () => _showSummary(e),
                            child: _SavedPin(
                              key: ValueKey('map_saved_pin_${e.id}'),
                            ),
                          ),
                        ),
                      ),
                ],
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
                        .map(
                          (c) => PopupMenuItem(
                            value: c,
                            child: Text(
                              c == 'Tất cả'
                                  ? AppStrings.of(context, 'allLabel')
                                  : c,
                            ),
                          ),
                        )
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
                            explore.selectedCity == 'Tất cả'
                                ? AppStrings.of(context, 'allLabel')
                                : explore.selectedCity,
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
                        onChanged: (v) {
                          setState(() {});
                          ref.read(exploreProvider.notifier).setSearchQuery(v);
                        },
                        decoration: InputDecoration(
                          hintText: AppStrings.of(context, 'searchPlacesHint'),
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary(context),
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 20,
                            color: AppColors.textSecondary(context),
                          ),
                          suffixIcon: _searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: AppStrings.of(context, 'close'),
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                    ref
                                        .read(exploreProvider.notifier)
                                        .setSearchQuery('');
                                  },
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

          // Hàng chip lọc nhanh nổi trên bản đồ, dưới thanh tìm kiếm:
          // bấm chip lọc ghim + gợi ý, bấm lại để hiện tất cả.
          Positioned(
            left: 16,
            right: 16,
            top: topPadding + 66,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < _filterLabelKeys.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    AppFilterChip(
                      key: ValueKey('map_filter_chip_$i'),
                      icon: _filterIcons[i],
                      label: AppStrings.of(context, _filterLabelKeys[i]),
                      selected: _filterChip == i,
                      onTap: () => setState(
                        () => _filterChip = _filterChip == i ? null : i,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Banner khi tile bản đồ tải lỗi (mất mạng / OSM chặn).
          // Đặt dưới cụm nút góc phải (topPadding + 114 + 88 = 202) để
          // không đè lên nút Đã lưu khi mất mạng.
          if (_tileError)
            Positioned(
              left: 16,
              right: 16,
              top: topPadding + 210,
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
                          // Trục xuất tile lỗi khỏi ImageCache TRƯỚC khi
                          // rebuild để lần bấm đầu tiên tải lại thật
                          // (completer lỗi cũ vẫn nằm trong cache).
                          PaintingBinding.instance.imageCache.clear();
                          PaintingBinding.instance.imageCache.clearLiveImages();
                          setState(() {
                            _tileKey++;
                            _tileError = false;
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryFilled,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        child: Text(AppStrings.of(context, 'retry')),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Thẻ tóm tắt quán đang chỉ đường (focus từ chi tiết quán).
          if (widget.hasFocus &&
              (widget.focusLabel?.isNotEmpty ?? false) &&
              _summaryItem == null &&
              !_tileError)
            Positioned(
              left: 16,
              right: 142,
              top: topPadding + 114,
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
                  subtitle: Text(AppStrings.of(context, 'viewingPlaceOnMap')),
                  trailing: IconButton(
                    key: const ValueKey('map_focus_directions_button'),
                    tooltip: AppStrings.of(context, 'directions'),
                    icon: const Icon(
                      Icons.directions,
                      color: AppColors.primaryFilled,
                    ),
                    onPressed: () async {
                      final opened = await launchUrl(
                        mapDirectionsUri(widget.focusLat!, widget.focusLng!),
                        mode: LaunchMode.externalApplication,
                      );
                      if (!opened && context.mounted) {
                        showTopAppToast(context, 'Không mở được Google Maps');
                      }
                    },
                  ),
                ),
              ),
            ),

          // Cụm nút góc phải trên bản đồ: Trung tâm + Đã lưu kèm
          // badge số lượng đếm từ danh sách đã lưu thật.
          Positioned(
            right: 16,
            top: topPadding + 114,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _MapActionButton(
                  key: const ValueKey('map_my_location_button'),
                  icon: Icons.center_focus_strong_outlined,
                  label: AppStrings.of(context, 'myLocation'),
                  onTap: () => _mapController.move(
                    _cityCenter(explore.selectedCity),
                    12.5,
                  ),
                ),
                const SizedBox(height: 8),
                _MapActionButton(
                  key: const ValueKey('map_saved_button'),
                  icon: Icons.favorite,
                  iconColor: AppColors.accentPink,
                  label: AppStrings.of(context, 'savedTab'),
                  badgeCount: savedItems.length,
                  onTap: _openSavedSheet,
                ),
              ],
            ),
          ),

          // Sheet gợi ý kéo được: mặc định chỉ dải peek ở đáy, bản đồ
          // chiếm gần hết màn hình. Kéo lên xem "Gợi ý gần đây".
          // Khi thẻ địa điểm đang hiện thì ẩn sheet hẳn để dòng gợi
          // ý không lộ phía sau thẻ + thanh điều hướng (lỗi đè UI
          // trên máy thật). Đóng thẻ, sheet trở lại kích thước
          // trước đó qua _closeSummary.
          if (_summaryItem == null)
            LayoutBuilder(
              builder: (context, parentConstraints) {
                final peek = _sheetPeekSize;
                final peekPx = peek * parentConstraints.maxHeight;
                return DraggableScrollableSheet(
                  controller: _sheetController,
                  initialChildSize: peek,
                  // Peek tối thiểu: kéo xuống hết cỡ vẫn còn tay cầm +
                  // tiêu đề + dòng gợi ý đầu phía trên nav pill,
                  // không đóng hẳn.
                  minChildSize: peek,
                  maxChildSize: 0.85,
                  snap: true,
                  snapSizes: [peek, if (peek < 0.45) 0.5, 0.85],
                  builder: (context, scrollController) {
                    return Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceBg(context),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AppColors.sheetTopRadius),
                        ),
                        boxShadow: AppColors.isDark(context)
                            ? null
                            : AppColors.navShadow,
                      ),
                      child: NotificationListener<ScrollEndNotification>(
                        onNotification: (notification) {
                          // Kết thúc kéo/cuộn dọc của sheet: nếu sheet
                          // lỡ ở dưới peek thì kéo về peek ngay.
                          if (notification.depth == 0 &&
                              _sheetController.isAttached &&
                              _sheetController.size < peek - 0.01) {
                            _sheetController.animateTo(
                              peek,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                            );
                          }
                          return false;
                        },
                        child: LayoutBuilder(
                          builder: (context, sheetConstraints) =>
                              SingleChildScrollView(
                                controller: scrollController,
                                child: buildSheetContent(
                                  // Mở rộng quá peek một đoạn mới hiện
                                  // các dòng gợi ý còn lại.
                                  showAllSuggestions:
                                      sheetConstraints.maxHeight > peekPx + 24,
                                ),
                              ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),

          // Thẻ nhỏ khi chạm ghim, nổi phía trên thanh điều hướng
          // (đệm đáy shell 104 + đệm hệ thống), có nút đóng.
          if (_summaryItem != null)
            Positioned(
              left: 16,
              right: 16,
              bottom:
                  AppColors.shellBottomPadding +
                  MediaQuery.of(context).padding.bottom,
              child: _SummaryCard(
                item: _summaryItem!,
                isSaved: savedIds.contains(_summaryItem!.id),
                onToggleSave: () async {
                  final item = _summaryItem!;
                  final wasSaved = savedIds.contains(item.id);
                  if (item.isFood) {
                    final food = explore.foods.cast<FoodItem?>().firstWhere(
                      (f) => f?.id == item.id,
                      orElse: () => MockCatalog.foodById(item.id),
                    );
                    if (food != null) {
                      await toggleSavedFood(ref, food);
                    }
                  } else {
                    await ref
                        .read(exploreProvider.notifier)
                        .toggleSavePlace(item.id);
                  }
                  if (context.mounted) {
                    showTopAppToast(
                      context,
                      wasSaved
                          ? 'Đã bỏ khỏi yêu thích'
                          : 'Đã lưu vào yêu thích',
                    );
                  }
                },
                onClose: _closeSummary,
                onDirections: () => _openDirections(_summaryItem!),
                onDetail: () => context.push(_summaryItem!.detailRoute),
                onAddToTrip: () async {
                  final item = _summaryItem!;
                  final added = await showAddToTripSheet(
                    context,
                    ref,
                    title: item.name,
                    category: item.tripCategory,
                    costVnd: item.costVnd,
                    time: item.tripTime,
                  );
                  if (added && context.mounted) {
                    showTopAppToast(context, 'Đã thêm vào chuyến đi');
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Một dòng gợi ý trong sheet: ảnh nhỏ, tên, sao + địa chỉ ngắn.
/// Chạm mở chi tiết địa điểm/quán.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.item, required this.onTap});

  final _MapItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: ValueKey('map_suggestion_${item.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            AppImage(path: item.image, width: 52, height: 52, borderRadius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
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
            Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textSecondary(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Một mục hiển thị trên bản đồ: địa điểm hoặc quán ăn, đã tra đủ
/// tên/ảnh/tọa độ từ [MockCatalog] hoặc danh sách Explore đang tải.
class _MapItem {
  const _MapItem({
    required this.id,
    required this.isFood,
    required this.name,
    required this.subtitle,
    required this.image,
    required this.lat,
    required this.lng,
    required this.tripCategory,
    this.costVnd = 0,
    this.tripTime = '09:00',
    this.tags = const [],
  });

  factory _MapItem.fromPlace(PlaceSummary place) => _MapItem(
    id: place.id,
    isFood: false,
    name: place.originalName ?? place.name,
    subtitle: [
      '${place.rating.toStringAsFixed(1)} ★',
      if (place.address.isNotEmpty) place.address,
    ].join(' · '),
    image: place.image,
    lat: place.lat,
    lng: place.lng,
    tripCategory: place.category,
  );

  factory _MapItem.fromFood(FoodItem food) {
    final price = formatFoodPriceRange(food);
    return _MapItem(
      id: food.id,
      isFood: true,
      name: food.name,
      subtitle: [
        '${food.rating.toStringAsFixed(1)} ★',
        if (food.address.isNotEmpty)
          food.address
        else if (food.placeName.isNotEmpty)
          food.placeName,
        if (price.isNotEmpty) price,
      ].join(' · '),
      image: food.image,
      lat: food.lat,
      lng: food.lng,
      tripCategory: 'Ăn uống',
      costVnd: food.priceMinVnd,
      tripTime: food.tags.contains('Ăn đêm')
          ? '19:00'
          : food.tags.contains('Cà phê')
          ? '08:30'
          : '12:00',
      tags: food.tags,
    );
  }

  final String id;
  final bool isFood;
  final String name;
  final String subtitle;
  final String image;
  final double lat;
  final double lng;
  final String tripCategory;
  final int costVnd;
  final String tripTime;

  /// Nhãn quán (Ăn đêm/Cà phê...) để ghim đã lưu lọc theo chip
  /// giống danh sách gợi ý; địa điểm để rỗng.
  final List<String> tags;

  String get detailRoute => isFood ? '/food/$id' : '/place/$id';
}

/// Gộp danh sách đã lưu thật cho bản đồ: id từ `savedItemsProvider`
/// (quán trong `tp_v1_saved` + mục mẫu đã lưu) tra sang MockCatalog,
/// cộng địa điểm vừa bookmark trong phiên ([explorePlaces] isSaved).
/// Id không tra được thì bỏ qua để ghim/thẻ không hiện sai vị trí.
List<_MapItem> _resolveSavedItems(
  Iterable<String> savedIds,
  List<PlaceSummary> explorePlaces,
) {
  final result = <_MapItem>[];
  final seen = <String>{};
  void add(_MapItem? item) {
    if (item == null || item.lat == 0 && item.lng == 0) return;
    if (seen.add(item.id)) result.add(item);
  }

  for (final id in savedIds) {
    final food = MockCatalog.foodById(id);
    if (food != null) {
      add(_MapItem.fromFood(food));
      continue;
    }
    final place =
        explorePlaces.where((p) => p.id == id).firstOrNull ??
        MockCatalog.placeById(id);
    if (place != null) add(_MapItem.fromPlace(place));
  }
  for (final place in explorePlaces) {
    if (place.isSaved) add(_MapItem.fromPlace(place));
  }
  return result;
}

/// Ghim thường: tròn xanh #0284C7 viền trắng, icon theo loại mục.
class _ItemPin extends StatelessWidget {
  const _ItemPin({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryFilled,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: AppColors.cardShadow,
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }
}

/// Ghim đã lưu: giọt nước hồng #E11D48 kèm tim trắng ở đầu ghim.
class _SavedPin extends StatelessWidget {
  const _SavedPin({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        const Icon(
          Icons.location_on,
          color: AppColors.accentPink,
          size: 46,
          shadows: [Shadow(color: Colors.black26, blurRadius: 6)],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 9),
          child: Icon(Icons.favorite, color: Colors.white, size: 16),
        ),
      ],
    );
  }
}

/// Nút pill góc phải trên bản đồ (Trung tâm / Đã lưu + badge).
class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.badgeCount,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(999),
      elevation: AppColors.isDark(context) ? 0 : 2,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: iconColor ?? AppColors.primaryFilled),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
              if (badgeCount != null) ...[
                const SizedBox(width: 6),
                Container(
                  key: const ValueKey('map_saved_badge'),
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: const BoxDecoration(
                    color: AppColors.accentPink,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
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

/// Thẻ nhỏ khi chạm ghim, nổi phía trên thanh điều hướng: ảnh, tên,
/// sao + địa chỉ, nút Chỉ đường (mở Google Maps), Chi tiết và
/// Thêm vào chuyến, nút đóng.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.item,
    required this.isSaved,
    required this.onToggleSave,
    required this.onClose,
    required this.onDirections,
    required this.onDetail,
    required this.onAddToTrip,
  });

  final _MapItem item;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onClose;
  final VoidCallback onDirections;
  final VoidCallback onDetail;
  final VoidCallback onAddToTrip;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('map_summary_card'),
      elevation: 8,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppImage(
                  path: item.image,
                  width: 64,
                  height: 64,
                  borderRadius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('map_summary_favorite'),
                  icon: Icon(
                    isSaved ? Icons.favorite : Icons.favorite_border,
                    size: 21,
                    color: isSaved
                        ? AppColors.accentPink
                        : AppColors.textSecondary(context),
                  ),
                  tooltip: isSaved
                      ? AppStrings.of(context, 'unfavoriteLabel')
                      : AppStrings.of(context, 'favoriteLabel'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggleSave,
                ),
                IconButton(
                  key: const ValueKey('map_summary_close'),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: AppStrings.of(context, 'close'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('map_summary_add_to_trip'),
                      onPressed: onAddToTrip,
                      icon: const Icon(Icons.add, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          AppStrings.of(context, 'addToTrip'),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryFilled,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('map_directions_button'),
                          onPressed: onDirections,
                          icon: const Icon(Icons.directions, size: 17),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              AppStrings.of(context, 'directions'),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            fixedSize: const Size.fromHeight(44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('map_summary_detail'),
                          onPressed: onDetail,
                          style: OutlinedButton.styleFrom(
                            fixedSize: const Size.fromHeight(44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              AppStrings.of(context, 'detailsLabel'),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sheet danh sách đã lưu: lọc Tất cả / Địa điểm / Quán ăn, chạm một
/// mục gọi [onSelect] (màn bản đồ đóng sheet, bay tới ghim, hiện thẻ).
class _SavedItemsSheet extends ConsumerStatefulWidget {
  const _SavedItemsSheet({required this.onSelect});

  final ValueChanged<_MapItem> onSelect;

  @override
  ConsumerState<_SavedItemsSheet> createState() => _SavedItemsSheetState();
}

class _SavedItemsSheetState extends ConsumerState<_SavedItemsSheet> {
  // 0 = Tất cả, 1 = Địa điểm, 2 = Quán ăn.
  int _filter = 0;
  static const _labelKeys = ['allLabel', 'places', 'restaurants'];

  @override
  Widget build(BuildContext context) {
    final savedState = ref.watch(savedItemsProvider);
    final explore = ref.watch(exploreProvider);
    final items = _resolveSavedItems(
      savedState.entries.map((e) => e.placeId),
      explore.places,
    );
    final visible = items.where((e) {
      return switch (_filter) {
        1 => !e.isFood,
        2 => e.isFood,
        _ => true,
      };
    }).toList();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.favorite,
                    color: AppColors.accentPink,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${AppStrings.of(context, 'savedTab')} (${items.length})',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _labelKeys.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      AppFilterChip(
                        label: AppStrings.of(context, _labelKeys[i]),
                        selected: _filter == i,
                        onTap: () => setState(() => _filter = i),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: visible.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            _filter == 2
                                ? 'Chưa lưu quán ăn nào. Bấm tim ở màn '
                                      'Ăn uống để lưu quán nhé.'
                                : 'Chưa lưu địa điểm nào. Bấm biểu tượng '
                                      'lưu ở địa điểm để xem lại tại đây.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: visible.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 68),
                        itemBuilder: (context, i) {
                          final item = visible[i];
                          return ListTile(
                            key: ValueKey('map_saved_item_${item.id}'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            leading: AppImage(
                              path: item.image,
                              width: 56,
                              height: 56,
                              borderRadius: 12,
                            ),
                            title: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              item.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(
                              Icons.favorite,
                              color: AppColors.accentPink,
                              size: 18,
                            ),
                            onTap: () => widget.onSelect(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
