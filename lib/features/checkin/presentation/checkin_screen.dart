import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/sky_background.dart';
import '../../auth/application/auth_provider.dart';
import '../../explore/application/explore_provider.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/data/feed_repository.dart';

/// Check-in 2 bước (Hình 14.21 → 14.22).
/// BỎ "+10 sao" (10 sao là phí mở trip mới). Chỉ hiển thị quy tắc thưởng
/// theo mức xác thực, tối đa 50 sao/ngày (mục 4.6 đặc tả).
class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({super.key});

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  int _step = 1;
  String? _selectedPlace;
  String? _photoPath;
  bool _fromCamera = false;
  int _rating = 5;
  bool _isPublic = true;
  final _captionCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  // Tâm bản đồ thu nhỏ (Hình 14.21): vị trí hiện tại nếu đã có quyền,
  // mặc định Hồ Hoàn Kiếm (Hà Nội) khi chưa có vị trí.
  LatLng _mapCenter = const LatLng(21.0278, 105.8342);

  @override
  void initState() {
    super.initState();
    _loadMapCenter();
  }

  /// Chỉ đọc vị trí khi quyền đã được cấp trước đó — không xin quyền ở
  /// đây (màn này vốn hiển thị "Chưa bật vị trí" khi chưa có quyền).
  Future<void> _loadMapCenter() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (!mounted) return;
      setState(() => _mapCenter = LatLng(pos.latitude, pos.longitude));
    } catch (_) {
      // Không lấy được vị trí thì giữ tâm mặc định Hà Nội.
    }
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _goStep2([String? placeName]) {
    setState(() {
      if (placeName != null) _selectedPlace = placeName;
      _step = 2;
    });
  }

  Future<void> _openCamera() async {
    final path = await context.push<String>('/camera');
    if (path != null && mounted) {
      setState(() {
        _photoPath = path;
        _fromCamera = true;
      });
    }
  }

  Future<void> _pickGallery() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked != null && mounted) {
        setState(() {
          _photoPath = picked.path;
          _fromCamera = false;
        });
      }
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Không thể mở thư viện: $e');
    }
  }

  void _openPlacePicker(List<String> placeNames) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Chọn địa điểm check-in',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          ...placeNames.map(
            (name) => ListTile(
              leading: const Icon(
                Icons.location_on_outlined,
                color: AppColors.accentPink,
              ),
              title: Text(name),
              onTap: () {
                setState(() => _selectedPlace = name);
                Navigator.pop(ctx);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitCheckin(String activePlace) async {
    final caption = _captionCtrl.text.trim().isEmpty
        ? 'Vừa check-in tại $activePlace!'
        : _captionCtrl.text.trim();
    try {
      final earned = await ref.read(feedRepositoryProvider).createCheckin(
        placeName: activePlace,
        caption: caption,
        rating: _rating,
        isPublic: _isPublic,
        hasPhoto: _photoPath != null || _fromCamera,
      );
      await ref.read(authProvider.notifier).refreshUser();
      await ref.read(feedProvider.notifier).load();
      if (!mounted) return;
      showTopAppToast(
        context,
        earned > 0
            ? 'Đã check-in! (+$earned sao)'
            : 'Đã check-in! (Đã đạt tối đa 50 sao/ngày)',
      );
      context.pop();
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Check-in thất bại: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = ref.watch(exploreProvider).places;
    final placeNames = places
        .map((p) => p.originalName ?? p.name)
        .toList();
    final activePlace = _selectedPlace ??
        (placeNames.isNotEmpty ? placeNames.first : 'Hồ Hoàn Kiếm');

    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 28,
                        color: AppColors.textPrimary(context),
                      ),
                      onPressed: () => context.pop(),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Check-in',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _step == 1
                    ? _buildStep1(context, placeNames)
                    : _buildStep2(context, placeNames, activePlace),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(BuildContext context, List<String> placeNames) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = placeNames
        .where((p) => q.isEmpty || p.toLowerCase().contains(q))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Thumbnail bản đồ thật (Hình 14.21): mini FlutterMap không
          // tương tác, căn giữa vị trí hiện tại (mặc định Hà Nội).
          SizedBox(
            width: 64,
            height: 64,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _mapCenter,
                  initialZoom: 11,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'app.ondetour.goroute_fe',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _mapCenter,
                        width: 28,
                        height: 28,
                        child: const Icon(
                          Icons.location_on,
                          color: AppColors.accentPink,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppColors.isDark(context)
                  ? null
                  : AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.search,
                  size: 24,
                  color: AppColors.textSecondary(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _goStep2(
                      filtered.isNotEmpty ? filtered.first : null,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Tìm quán, địa danh, địa chỉ...',
                      hintStyle: TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondary(context),
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Wrap thay Row: màn hẹp (320px) 2 chip vượt ~39px — chip
          // thứ 2 xuống dòng dưới thay vì tràn; màn rộng vẫn 1 dòng.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _outlineChip(
                context,
                icon: Icons.my_location,
                label: 'Vị trí hiện tại',
                onTap: () => _goStep2(
                  filtered.isNotEmpty ? filtered.first : null,
                ),
              ),
              _outlineChip(
                context,
                icon: Icons.add_location_alt_outlined,
                label: 'Ghim bản đồ',
                onTap: () => _goStep2(),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Icon(
                Icons.send,
                size: 20,
                color: AppColors.textPrimary(context),
              ),
              const SizedBox(width: 8),
              Text(
                'Gần đây',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Chưa bật vị trí. Bật vị trí để xem địa điểm quanh bạn, hoặc tìm theo tên ở trên.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
              height: 1.4,
            ),
          ),
          if (filtered.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...filtered.map(
              (name) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.place_outlined,
                  color: AppColors.primary,
                ),
                title: Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _goStep2(name),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _outlineChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.textSecondary(context).withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.textPrimary(context)),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2(
    BuildContext context,
    List<String> placeNames,
    String activePlace,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: GestureDetector(
            onTap: () => _openPlacePicker(placeNames),
            child: Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.isDark(context)
                    ? null
                    : AppColors.cardShadow,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.add_location_alt_outlined,
                    size: 24,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _selectedPlace ?? 'Chọn địa điểm',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _selectedPlace != null
                            ? AppColors.textPrimary(context)
                            : AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 24, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_photoPath != null)
                    Image.file(
                      File(_photoPath!),
                      fit: BoxFit.cover,
                      // File ảnh có thể bị xóa ngoài app — lỗi thì hiện ô xám + icon thay vì crash.
                      errorBuilder: (context, error, stackTrace) =>
                          Container(
                            color: AppColors.border(context),
                            child: const Icon(Icons.broken_image, size: 48),
                          ),
                    )
                  else ...[
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFFDCE9C8),
                            Color(0xFFBFD9C0),
                            Color(0xFFA8D8EA),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 90,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _FriendAvatar(
                          initials: 'MA',
                          color: Color(0xFF2196F3),
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 84,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _FriendAvatar(
                          initials: 'LS',
                          color: Color(0xFF43A047),
                        ),
                      ),
                    ),
                  ],
                  Positioned(
                    top: 12,
                    left: 12,
                    child: GestureDetector(
                      onTap: _openCamera,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.camera_alt_outlined,
                              size: 18,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Thêm góc khác',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Row(
                      children: [
                        _darkCircleButton(Icons.download, () {}),
                        const SizedBox(width: 8),
                        _darkCircleButton(
                          Icons.close,
                          () => setState(() {
                            if (_photoPath != null) {
                              _photoPath = null;
                            } else {
                              _step = 1;
                            }
                          }),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: TextField(
                        controller: _captionCtrl,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.white,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Nói gì đó về ảnh này...',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: Colors.white70,
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Đánh giá 5 sao & công khai (giữ đúng đặc tả mục 4.6)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              ...List.generate(5, (i) {
                final star = i + 1;
                return GestureDetector(
                  onTap: () => setState(() => _rating = star),
                  child: Icon(
                    star <= _rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: AppColors.starAmber,
                    size: 24,
                  ),
                );
              }),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _isPublic = !_isPublic),
                child: Row(
                  children: [
                    Icon(
                      _isPublic ? Icons.public : Icons.lock_outline,
                      size: 16,
                      color: AppColors.textSecondary(context),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _isPublic ? 'Công khai' : 'Riêng tư',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Sao thưởng theo mức xác thực, tối đa 50 sao/ngày',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary(context),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          color: AppColors.surfaceBg(context),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Row(
            children: [
              _roundButton(
                background: AppColors.accentPink,
                icon: Icons.camera_alt,
                iconColor: Colors.white,
                onTap: _openCamera,
              ),
              const SizedBox(width: 12),
              _roundButton(
                background: AppColors.isDark(context)
                    ? AppColors.darkCard
                    : const Color(0xFFE5E7EB),
                icon: Icons.image_outlined,
                iconColor: AppColors.textPrimary(context),
                onTap: _pickGallery,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => _submitCheckin(activePlace),
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.cardBg(context),
                      borderRadius: BorderRadius.circular(27),
                      border: Border.all(color: AppColors.border(context)),
                      boxShadow: AppColors.isDark(context)
                          ? null
                          : AppColors.cardShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Tiếp tục',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward,
                          size: 20,
                          color: AppColors.textPrimary(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _darkCircleButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    );
  }

  Widget _roundButton({
    required Color background,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: 25, color: iconColor),
      ),
    );
  }
}

class _FriendAvatar extends StatelessWidget {
  const _FriendAvatar({required this.initials, required this.color});

  final String initials;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: AppColors.cardShadow,
      ),
      child: Center(
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
