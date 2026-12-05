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
import '../../explore/application/explore_provider.dart';
import '../../explore/data/explore_models.dart';
import '../../home/application/home_provider.dart';
import '../../home/presentation/home_sections.dart';

/// Trang chủ / Bản đồ (Hình 14.9): bản đồ sáng OpenStreetMap, chọn thành phố,
/// tìm địa điểm, chuông, chip Đề xuất/Bạn bè/Sự kiện, bottom sheet
/// "Khuya rồi, ăn gì đây?" & "Điểm đến quanh {city}".
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _mapController = MapController();
  final _searchCtrl = TextEditingController();
  int _selectedChip = 0; // 0 = Đề xuất (mặc định hồng như Hình 14.9)
  PlaceSummary? _selectedPlace;
  FriendMapPin? _selectedFriend;
  bool _sheetExpanded = true; // Thu gọn = xem bản đồ, mở rộng = xem danh sách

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
    super.dispose();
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
    final places = explore.places.where((p) {
      if (_selectedChip == 3) return p.category == 'Tham quan';
      return true;
    }).toList();
    final showFriends = _selectedChip == 1 || _selectedChip == 0;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _cityCenter(explore.selectedCity),
              initialZoom: 12.2,
              onTap: (_, _) => setState(() {
                _selectedPlace = null;
                _selectedFriend = null;
              }),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.ondetour.goroute_fe',
              ),
              MarkerLayer(
                markers: [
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
            ],
          ),

          // Thanh trên cùng: Chọn thành phố + Tìm địa điểm + Chuông (Hình 14.9)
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

          // Thẻ popup khi chạm marker
          if (_selectedPlace != null || _selectedFriend != null)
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

          // Bottom sheet "Khuya rồi, ăn gì đây?" + "Điểm đến quanh Hà Nội" (Hình 14.9)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 16, bottom: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: CircleIconButton(
                      icon: Icons.my_location,
                      size: 42,
                      onTap: () => _mapController.move(
                        _cityCenter(explore.selectedCity),
                        12.5,
                      ),
                    ),
                  ),
                ),
                FilterChipRow(
                  labels: _filterLabels,
                  icons: _filterIcons,
                  selectedIndex: _selectedChip,
                  onSelected: (i) => setState(() => _selectedChip = i),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBg(context),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    boxShadow: AppColors.isDark(context)
                        ? null
                        : AppColors.navShadow,
                  ),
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
                                  color: AppColors.muted.withValues(
                                    alpha: 0.4,
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                          // Chuyển bản đồ / danh sách (§4.1): thu gọn sheet
                          // để xem bản đồ, mở rộng để xem danh sách.
                          GestureDetector(
                            onTap: () => setState(
                              () => _sheetExpanded = !_sheetExpanded,
                            ),
                            child: Icon(
                              _sheetExpanded
                                  ? Icons.keyboard_arrow_down
                                  : Icons.keyboard_arrow_up,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Home (§4.1): chuyến đi sắp tới + hoạt động tiếp theo.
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
                      if (_sheetExpanded) ...[
                      Text(
                        'Khuya rồi, ăn gì đây?',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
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
                              onTap: () => context.push('/map/explore'),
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
                              label: 'Hỏi Pengoo',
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
                      // Tour & hoạt động công khai gần bạn (§4.1).
                      HomeNearbyToursSection(places: places),
                      ],
                    ],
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
                AppImage(path: place.image,
                  width: 162,
                  height: 112,
                  borderRadius: 16,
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
