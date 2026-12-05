import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../application/passport_provider.dart';
import '../data/passport_models.dart';

/// Màn Hộ chiếu (Passport) — làm mới hoàn toàn ở vòng §7.1.
///
/// 3 tab: Tổng quan (số tem + tỉnh đã đến + xã/phường) / Bản đồ (điểm
/// đã đến trên OSM) / Timeline (mốc đã đến theo thời gian).
///
/// Số liệu lấy HOÀN TOÀN từ server (`GET /v1/api/passport*`). Khi chưa
/// có check-in nào, server trả rỗng và màn hình hiện empty state —
/// TUYỆT ĐỐI KHÔNG dùng số 18/34 từ ảnh marketing cũ (mock đó đã xóa).
/// Ảnh tỉnh dùng ảnh thật sẵn có trong `assets/images/places/`.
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
            icon: Icon(
              Icons.arrow_back,
              color: AppColors.textPrimary(context),
            ),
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
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary(context),
            indicatorColor: AppColors.primary,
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
                    // Hướng 3: lỗi tải hộ chiếu có nút thử lại (mẫu Feed).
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

/// Gán ảnh thật cho tỉnh theo tên (ảnh sẵn có trong assets).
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
  return AppImages.fallbackPhoto;
}

String _formatDate(DateTime? date) {
  if (date == null) return '';
  return '${date.day}/${date.month}/${date.year}';
}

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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
                  const Text('🐧', style: TextStyle(fontSize: 40)),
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
            Icon(icon, color: AppColors.primary, size: 24),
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

class _PassportMapTab extends StatelessWidget {
  const _PassportMapTab({required this.points});

  final List<PassportMapPoint> points;

  @override
  Widget build(BuildContext context) {
    final withCoords = points.where((p) => p.hasCoords).toList();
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
    final center = LatLng(
      withCoords.map((p) => p.lat!).reduce((a, b) => a + b) /
          withCoords.length,
      withCoords.map((p) => p.lng!).reduce((a, b) => a + b) /
          withCoords.length,
    );
    return FlutterMap(
      options: MapOptions(initialCenter: center, initialZoom: 6),
      children: [
        TileLayer(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'app.ondetour.goroute_fe',
        ),
        MarkerLayer(
          markers: withCoords
              .map(
                (p) => Marker(
                  point: LatLng(p.lat!, p.lng!),
                  width: 38,
                  height: 38,
                  child: Tooltip(
                    message: p.name ?? p.ward ?? p.province ?? '',
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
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
              )
              .toList(),
        ),
      ],
    );
  }
}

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
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = items[i];
        final subtitle = [
          if (item.ward != null) item.ward,
          if (item.province != null) item.province,
        ].join(' · ');
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardBg(context),
            borderRadius: BorderRadius.circular(14),
            boxShadow: AppColors.isDark(context)
                ? null
                : AppColors.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.place, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                _formatDate(item.visitedAt),
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
