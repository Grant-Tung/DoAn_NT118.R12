import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../application/passport_provider.dart';
import '../data/passport_models.dart';

/// Màn Hộ chiếu (Passport).
///
/// 3 tab: Tổng quan (tem/tỉnh/xã-phường + thống kê 3 miền Bắc-Trung-Nam
/// + lưới 12 huy hiệu + tỉnh đã đến) / Bản đồ (ghim tỉnh đã đi trên
/// OSM) / Timeline (dòng thời gian chuyến đã qua).
///
/// Remote lấy số liệu từ server (`GET /v1/api/passport*`); demo
/// offline dùng dữ liệu mẫu 14 tỉnh của Công Tùng @congtung.di, khớp
/// Profile. TUYỆT ĐỐI KHÔNG dùng số 18/34 từ ảnh marketing cũ.
/// Màn nằm ngoài shell (route đẩy từ Profile) nên đệm đáy chỉ cần
/// safe area, không cần `shellBottomPadding`.
class PassportScreen extends ConsumerWidget {
  const PassportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(passportProvider);
    final passport = state.passport;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.settingsScreenBg(context),
        appBar: AppBar(
          backgroundColor: AppColors.settingsScreenBg(context),
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
            onPressed: () => context.pop(),
          ),
          title: Text(
            'Hộ chiếu du lịch',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          bottom: TabBar(
            labelColor: AppColors.primaryFilled,
            unselectedLabelColor: AppColors.textSecondary(context),
            indicatorColor: AppColors.primaryFilled,
            tabs: const [
              Tab(text: 'Tổng quan'),
              Tab(text: 'Bản đồ'),
              Tab(text: 'Timeline'),
            ],
          ),
        ),
        body: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _OverviewTab(
                    passport: passport,
                    error: state.error,
                    // lỗi tải hộ chiếu có nút thử lại (mẫu Feed).
                    onRetry: () =>
                        ref.read(passportProvider.notifier).loadAll(),
                  ),
                  _PassportMapTab(points: state.mapPoints),
                  _TimelineTab(items: state.timeline),
                ],
              ),
      ),
    );
  }
}

/// Gán ảnh có sẵn cho tỉnh theo tên (ảnh sẵn có trong assets).
/// Tỉnh lạ chưa có ảnh riêng -> ảnh fallback (Hồ Hoàn Kiếm).
String _provincePhoto(String province) {
  final name = province.toLowerCase();
  if (name.contains('hà nội')) return AppImages.hanoiLake;
  if (name.contains('huế')) return AppImages.hueCitadel;
  if (name.contains('đà nẵng')) return AppImages.daNangBeach;
  if (name.contains('hội an') || name.contains('quảng nam')) {
    return AppImages.hoiAnLanterns;
  }
  if (name.contains('đà lạt') || name.contains('lâm đồng')) {
    return AppImages.mountainClouds;
  }
  if (name.contains('hạ long') || name.contains('quảng ninh')) {
    return AppImages.halong;
  }
  if (name.contains('sa pa') || name.contains('lào cai')) {
    return AppImages.saPaTerraces;
  }
  if (name.contains('hà giang')) return AppImages.haGiang;
  if (name.contains('ninh bình')) return AppImages.ninhBinh;
  if (name.contains('hồ chí minh') || name.contains('sài gòn')) {
    return AppImages.saigon;
  }
  if (name.contains('cần thơ') || name.contains('mê kông')) {
    return AppImages.mekong;
  }
  if (name.contains('khánh hòa') || name.contains('nha trang')) {
    return AppImages.resortPool;
  }
  if (name.contains('bình định') || name.contains('quy nhơn')) {
    return AppImages.daNangBeach;
  }
  if (name.contains('vũng tàu')) return AppImages.halongKayak;
  return AppImages.fallbackPhoto;
}

String _formatDate(DateTime? date) {
  if (date == null) return '';
  return '${date.day}/${date.month}/${date.year}';
}

/// Nhãn tháng/năm cho timeline, vd '11/2026'.
String _formatMonthYear(DateTime? date) {
  if (date == null) return '';
  return '${date.month}/${date.year}';
}

TextStyle _sectionTitle(BuildContext context) => TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  color: AppColors.textPrimary(context),
);

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.passport, this.error, this.onRetry});

  final Passport passport;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isEmpty =
        passport.stamps == 0 &&
        passport.provinces.isEmpty &&
        passport.visitedWards.isEmpty;
    final visited = resolveVisitedProvinces(passport.provinces);
    final counts = regionCounts(visited);
    final badges = passportBadges(provinces: visited, stamps: passport.stamps);
    final unlockedCount = badges.where((b) => b.unlocked).length;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error!),
                  if (onRetry != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: onRetry,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ],
              ),
            ),
          Row(
            children: [
              _StatCard(
                label: 'Tem đã có',
                value: '${passport.stamps}',
                icon: Icons.verified,
              ),
              const SizedBox(width: 12),
              _StatCard(
                label: 'Tỉnh đã đến',
                value: '${passport.provinces.length}',
                icon: Icons.public,
              ),
              const SizedBox(width: 12),
              _StatCard(
                label: 'Xã/phường',
                value: '${passport.visitedWards.length}',
                icon: Icons.place_outlined,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Thống kê theo miền', style: _sectionTitle(context)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final region in VietnamRegion.values) ...[
                if (region != VietnamRegion.north) const SizedBox(width: 10),
                _RegionCard(
                  region: region,
                  count: counts[region]!,
                  total: visited.length,
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Huy hiệu thành tích',
                  style: _sectionTitle(context),
                ),
              ),
              Text(
                'Đã mở $unlockedCount/${badges.length}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 148,
            ),
            itemCount: badges.length,
            itemBuilder: (context, i) => _BadgeCard(badge: badges[i]),
          ),
          const SizedBox(height: 20),
          if (isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const GruntMascot(size: 72),
                  const SizedBox(height: 8),
                  Text(
                    'Chưa có tem nào',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Check-in tại các địa điểm bạn ghé thăm để nhận tem '
                    'và ghi dấu tỉnh đã đến vào hộ chiếu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              'Tỉnh đã đến',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.6,
              ),
              itemCount: passport.provinces.length,
              itemBuilder: (context, i) {
                final province = passport.provinces[i];
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppImage(
                        path: _provincePhoto(province),
                        fit: BoxFit.cover,
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.65),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        bottom: 8,
                        right: 10,
                        child: Text(
                          province,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (passport.visitedWards.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Xã/phường đã đến',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: passport.visitedWards
                    .map(
                      (w) => Chip(
                        label: Text(w),
                        backgroundColor: AppColors.cardBg(context),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primaryFilled, size: 24),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ thống kê 1 miền: tên miền, số tỉnh đã đi, thanh tỉ lệ so với
/// tổng số tỉnh đã đi (tổng 3 miền khớp số tỉnh của hộ chiếu).
class _RegionCard extends StatelessWidget {
  const _RegionCard({
    required this.region,
    required this.count,
    required this.total,
  });

  final VietnamRegion region;
  final int count;
  final int total;

  static const _colors = {
    VietnamRegion.north: AppColors.primaryFilled,
    VietnamRegion.central: AppColors.accentPink,
    VietnamRegion.south: Color(0xFF15803D),
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[region]!;
    return Expanded(
      child: Container(
        key: ValueKey('passport_region_${region.name}'),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          children: [
            Text(
              region.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$count tỉnh',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : count / total,
                minHeight: 6,
                backgroundColor: color.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon + màu cho từng huy hiệu (theo id trong `passportBadges`).
const _badgeStyles = <String, (IconData, Color)>{
  'first_step': (Icons.flag, AppColors.primaryFilled),
  'north_3': (Icons.terrain, Color(0xFF0369A1)),
  'central_3': (Icons.waves, AppColors.accentPink),
  'south_3': (Icons.eco, Color(0xFF15803D)),
  'three_regions': (Icons.public, Color(0xFF7C3AED)),
  'provinces_10': (Icons.map, AppColors.primaryFilled),
  'central_5': (Icons.beach_access, Color(0xFFEA580C)),
  'mountain_north': (Icons.landscape, Color(0xFF0F766E)),
  'coastal_4': (Icons.sailing, Color(0xFF0284C7)),
  'provinces_20': (Icons.emoji_events, Color(0xFFB45309)),
  'mekong_3': (Icons.directions_boat, Color(0xFF15803D)),
  'stamps_30': (Icons.verified, AppColors.accentPink),
};

/// Một ô huy hiệu: đã mở có màu + tên + tiến độ; chưa mở mờ, kèm
/// điều kiện mở và tiến độ hiện tại.
class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge});

  final PassportBadge badge;

  @override
  Widget build(BuildContext context) {
    final (icon, color) =
        _badgeStyles[badge.id] ?? (Icons.star, AppColors.primaryFilled);
    final unlocked = badge.unlocked;
    final muted = AppColors.textSecondary(context);
    return Opacity(
      opacity: unlocked ? 1 : 0.55,
      child: Container(
        key: ValueKey('passport_badge_${badge.id}'),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: unlocked
                ? color.withValues(alpha: 0.45)
                : AppColors.border(context),
          ),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: unlocked
                    ? color.withValues(alpha: 0.14)
                    : muted.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                unlocked ? icon : Icons.lock_outline,
                color: unlocked ? color : muted,
                size: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              badge.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 2),
            Expanded(
              child: Text(
                unlocked
                    ? badge.progressLabel
                    : '${badge.condition}\n${badge.progressLabel}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, height: 1.2, color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab Bản đồ: ghim các tỉnh đã đi tại tọa độ tỉnh lỵ, chạm ghim hiện
/// tên tỉnh ở thẻ đáy (ghim đang chọn đổi màu accentPink). Nền
/// fallback như MapScreen khi tile OSM chưa tải/mất mạng.
class _PassportMapTab extends StatefulWidget {
  const _PassportMapTab({required this.points});

  final List<PassportMapPoint> points;

  @override
  State<_PassportMapTab> createState() => _PassportMapTabState();
}

class _PassportMapTabState extends State<_PassportMapTab> {
  PassportMapPoint? _selected;

  @override
  Widget build(BuildContext context) {
    final withCoords = widget.points.where((p) => p.hasCoords).toList();
    if (withCoords.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Chưa có điểm nào trên bản đồ.\nCheck-in để ghi dấu nơi bạn đã đến.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
      );
    }
    final mapFallbackBg = AppColors.isDark(context)
        ? const Color(0xFF132038)
        : const Color(0xFFE8F0F8);
    final selected = _selected;
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            backgroundColor: mapFallbackBg,
            // Khung toàn Việt Nam để thấy đủ ghim 3 miền.
            initialCenter: const LatLng(16.2, 106.8),
            initialZoom: 5.1,
            onTap: (_, _) => setState(() => _selected = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.travelplanner.app',
              errorTileCallback: (_, _, _) {},
            ),
            MarkerLayer(
              markers: [
                for (final point in withCoords)
                  Marker(
                    point: LatLng(point.lat!, point.lng!),
                    width: 38,
                    height: 38,
                    child: GestureDetector(
                      key: ValueKey(
                        'passport_marker_${point.province ?? point.name}',
                      ),
                      onTap: () => setState(() => _selected = point),
                      child: Tooltip(
                        message: point.name ?? point.province ?? '',
                        child: Container(
                          decoration: BoxDecoration(
                            color: identical(point, selected)
                                ? AppColors.accentPink
                                : AppColors.primaryFilled,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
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
              ],
            ),
          ],
        ),
        Positioned(
          left: 16,
          top: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(999),
              boxShadow: AppColors.cardShadow,
            ),
            child: Text(
              '${withCoords.length} tỉnh đã đi',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
        ),
        if (selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: Container(
              key: const ValueKey('passport_map_selected'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(14),
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                children: [
                  const Icon(Icons.place, color: AppColors.accentPink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      selected.name ?? selected.province ?? 'Tỉnh đã đến',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  if (selected.province != null &&
                      selected.province != selected.name)
                    Text(
                      selected.province!,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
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

/// Tab Timeline: dòng thời gian dọc các chuyến đã qua — cột tháng/năm
/// bên trái, đường kẻ + chấm nối các mốc, thẻ tên chuyến + địa điểm.
class _TimelineTab extends StatelessWidget {
  const _TimelineTab({required this.items});

  final List<PassportTimelineItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Chưa có mốc nào trong timeline.\nCheck-in để bắt đầu hành trình của bạn.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final isLast = i == items.length - 1;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 52,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    _formatMonthYear(item.visitedAt),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryFilled,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                children: [
                  const SizedBox(height: 16),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.accentPink,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 2,
                      color: isLast
                          ? Colors.transparent
                          : AppColors.primaryFilled.withValues(alpha: 0.3),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                  child: Container(
                    key: ValueKey('passport_timeline_$i'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg(context),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: AppColors.isDark(context)
                          ? null
                          : AppColors.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        if (item.locationLabel.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.locationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          _formatDate(item.visitedAt),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
