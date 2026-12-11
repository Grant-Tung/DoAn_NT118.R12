import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/sky_background.dart';
import '../../auth/application/auth_provider.dart';
import '../../explore/application/explore_provider.dart';
import '../../explore/data/explore_models.dart';
import '../../feed/application/feed_provider.dart';
import '../../feed/data/feed_repository.dart';
import '../application/checkin_location.dart';

/// Check-in 2 bước.
/// BỎ "+10 sao" (10 sao là phí mở trip mới). Chỉ hiển thị quy tắc thưởng
/// theo mức xác thực, tối đa 50 sao/ngày.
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

  /// Lưu bản sao ảnh check-in vào thư mục ứng dụng trên máy.
  Future<void> _downloadPhoto() async {
    final path = _photoPath;
    if (path == null) {
      showTopAppToast(context, 'Chưa có ảnh để lưu');
      return;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/checkin_photos');
      await dir.create(recursive: true);
      final name =
          'checkin_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(path).copy('${dir.path}/$name');
      if (!mounted) return;
      showTopAppToast(context, 'Đã lưu ảnh vào thư mục ứng dụng');
    } catch (_) {
      if (!mounted) return;
      showTopAppToast(context, 'Không lưu được ảnh, thử lại sau');
    }
  }
  int _rating = 5;
  bool _isPublic = true;
  // Xác thực vị trí bằng GPS cho địa điểm đang chọn: null = chưa kiểm
  // tra, true/false = đã đo (đứng trong 500m hay không). Đo lại mỗi khi
  // đổi địa điểm ở bước 2.
  bool? _locationVerified;
  double? _verifiedDistanceM;
  bool _verifying = false;
  // Đang gửi check-in lên server — khóa nút "Tiếp tục" chống bấm 2 lần.
  bool _submitting = false;
  // Vị trí GPS thật (null = chưa lấy được) + đã bật vị trí hay chưa.
  LatLng? _currentPos;
  bool _locationOn = false;
  final _captionCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  // Tâm bản đồ thu nhỏ: vị trí hiện tại nếu đã có quyền,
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
      setState(() {
        _mapCenter = LatLng(pos.latitude, pos.longitude);
        _currentPos = _mapCenter;
        _locationOn = true;
      });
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

  void _goStep2([String? placeName, bool openPicker = false]) {
    setState(() {
      if (placeName != null) _selectedPlace = placeName;
      _step = 2;
    });
    // Sang bước 2 thì đo GPS để xác thực vị trí cho địa điểm đang chọn
    // (server thưởng sao theo mức xác thực — xem checkin_location.dart).
    final places = ref.read(exploreProvider).places;
    final place = _activePlaceSummary(places, _selectedPlace);
    if (place != null) unawaited(_verifyLocation(place));
    // "Ghim bản đồ": chưa có điểm nào được ghim — mở sheet chọn điểm
    // để nhập tay điểm check-in thay vì kẹt ở bước 2 không có địa điểm.
    if (openPicker) {
      final names = places
          .map((p) => p.originalName ?? p.name)
          .toList();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openPlacePicker(names),
      );
    }
  }

  /// Địa điểm đang chọn theo tên hiển thị (khớp tên gốc trước, tên
  /// thường sau); null khi danh sách địa điểm trống.
  PlaceSummary? _activePlaceSummary(
    List<PlaceSummary> places,
    String? selectedName,
  ) {
    if (places.isEmpty) return null;
    if (selectedName != null) {
      for (final p in places) {
        if ((p.originalName ?? p.name) == selectedName) return p;
      }
      for (final p in places) {
        if (p.name == selectedName) return p;
      }
    }
    return places.first;
  }

  /// Đo vị trí hiện tại rồi so với tọa độ địa điểm (bán kính 500m).
  /// Không có quyền/không lấy được vị trí -> chưa xác thực (false) nhưng
  /// KHÔNG chặn check-in — chỉ thưởng ít sao hơn theo bảng server.
  Future<void> _verifyLocation(PlaceSummary place) async {
    setState(() {
      _verifying = true;
      _locationVerified = null;
      _verifiedDistanceM = null;
    });
    bool verified = false;
    double? distanceM;
    LatLng? currentPos;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            timeLimit: Duration(seconds: 5),
          ),
        );
        currentPos = LatLng(pos.latitude, pos.longitude);
        distanceM = haversineMeters(
          pos.latitude,
          pos.longitude,
          place.lat,
          place.lng,
        );
        verified = distanceM <= kCheckinVerifyRadiusM;
      }
    } catch (_) {
      // Lấy vị trí lỗi -> giữ chưa xác thực.
    }
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _locationVerified = verified;
      _verifiedDistanceM = distanceM;
      if (currentPos != null) {
        _currentPos = currentPos;
        _locationOn = true;
      }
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
    } catch (_) {
      if (mounted) {
        showTopAppToast(context, 'Không thể mở thư viện. Thử lại sau.');
      }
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
                // Đổi địa điểm ở bước 2 -> đo lại GPS cho địa điểm mới.
                final place = _activePlaceSummary(
                  ref.read(exploreProvider).places,
                  name,
                );
                if (place != null) unawaited(_verifyLocation(place));
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Lỗi check-in rút gọn — không hiện raw DioException lên màn hình.
  String _friendlyCheckinError(Object e) {
    if (e is DioException) {
      if (e.response?.statusCode == 401) {
        return 'Phiên đăng nhập đã hết hạn. Đăng nhập lại nhé.';
      }
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.unknown:
          return 'Check-in thất bại: không có mạng. Thử lại sau.';
        default:
          break;
      }
    }
    return 'Check-in thất bại. Vui lòng thử lại.';
  }

  Future<void> _submitCheckin(String activePlace) async {
    // Khóa bấm 2 lần: nút "Tiếp tục" hiện trạng thái đang gửi.
    if (_submitting) return;
    setState(() => _submitting = true);
    final caption = _captionCtrl.text.trim().isEmpty
        ? 'Vừa check-in tại $activePlace!'
        : _captionCtrl.text.trim();
    // Gửi id địa điểm thật + cờ xác thực GPS đã đo (trước đây Remote
    // hardcode placeId 'hoan-kiem' và locationVerified=true).
    final places = ref.read(exploreProvider).places;
    final place = _activePlaceSummary(places, _selectedPlace);
    try {
      final earned = await ref.read(feedRepositoryProvider).createCheckin(
        placeName: activePlace,
        caption: caption,
        rating: _rating,
        isPublic: _isPublic,
        hasPhoto: _photoPath != null || _fromCamera,
        placeId: place?.id,
        locationVerified: _locationVerified == true,
      );
      await ref.read(authProvider.notifier).refreshUser();
      await ref.read(feedProvider.notifier).load();
      if (!mounted) return;
      setState(() => _submitting = false);
      // Xác nhận thành công + số sao NHẬN ĐƯỢC TỪ SERVER (earned)
      // không bịa số; earned == 0 nghĩa là đã đạt tối đa 50 sao/ngày.
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Check-in thành công!'),
          content: Text(
            earned > 0
                ? 'Bạn nhận được +$earned sao.'
                : 'Bạn đã đạt tối đa 50 sao/ngày nên lần này không cộng thêm sao.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              child: const Text('Xong'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showTopAppToast(context, _friendlyCheckinError(e));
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
                // gọn padding dọc 8 -> 0 (IconButton đã cao 48)
                // để ảnh preview bước 2 có thêm chỗ.
                padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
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
          // Thumbnail bản đồ thật: mini FlutterMap không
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
                    userAgentPackageName: 'com.travelplanner.app',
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
                // Chưa ghim điểm nào: sang bước 2 rồi mở sheet chọn điểm
                // để nhập tay điểm check-in (xem _goStep2).
                onTap: () => _goStep2(null, true),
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
            _locationOn
                ? 'Đã bật vị trí — chạm một địa điểm bên dưới để check-in, hoặc tìm theo tên ở trên.'
                : 'Chưa bật vị trí. Bật vị trí để xem địa điểm quanh bạn, hoặc tìm theo tên ở trên.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
              height: 1.4,
            ),
          ),
          if (placeNames.isEmpty) ...[
            const SizedBox(height: 8),
            AppEmptyState(
              icon: Icons.location_off_outlined,
              title: 'Chưa có địa điểm',
              subtitle: 'Không tải được danh sách địa điểm. Kiểm tra mạng rồi thử lại.',
              actionLabel: 'Thử lại',
              onAction: () =>
                  ref.read(exploreProvider.notifier).load(),
            ),
          ] else if (filtered.isEmpty) ...[
            const SizedBox(height: 8),
            AppEmptyState(
              icon: Icons.search_off_outlined,
              title: 'Không tìm thấy địa điểm',
              subtitle:
                  'Thử từ khóa khác, hoặc chọn một địa điểm gần bạn bên dưới.',
              actionLabel: 'Xóa tìm kiếm',
              onAction: () => setState(() => _searchCtrl.clear()),
            ),
          ] else ...[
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

  /// Hàng trạng thái xác thực vị trí ở bước 2: đã xác thực / chưa (kèm
  /// khoảng cách đo được) / đang đo — kèm nút đo lại khi chưa xác thực.
  Widget _buildVerifyRow(BuildContext context, PlaceSummary? place) {
    if (place == null) return const SizedBox.shrink();
    final verified = _locationVerified;
    final distance = _verifiedDistanceM;
    final IconData icon;
    final String text;
    final Color color;
    if (_verifying || verified == null) {
      icon = Icons.my_location;
      text = 'Đang xác thực vị trí...';
      color = AppColors.textSecondary(context);
    } else if (verified) {
      icon = Icons.verified;
      text =
          'Đã xác thực vị trí${distance != null ? ' (${formatCheckinDistance(distance)})' : ''} — thưởng sao đầy đủ';
      color = Colors.green;
    } else if (distance != null) {
      icon = Icons.location_off_outlined;
      text =
          'Bạn đang ${formatCheckinDistance(distance)} — đứng trong 500m để được xác thực';
      color = Colors.orange;
    } else {
      icon = Icons.location_off_outlined;
      text =
          'Chưa xác thực vị trí (cần bật GPS) — vẫn check-in được nhưng thưởng ít sao hơn';
      color = Colors.orange;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
      child: Row(
        children: [
          if (_verifying || verified == null)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
          if (!_verifying && verified != true)
            TextButton(
              onPressed: () => _verifyLocation(place),
              child: const Text('Kiểm tra lại'),
            ),
        ],
      ),
    );
  }

  /// Mini map xác nhận vị trí ở bước 2: tâm là vị trí GPS hiện tại nếu
  /// đã lấy được, nếu không thì tọa độ địa điểm đang chọn (fallback,
  /// không kẹt màn hình). Ghim hồng = địa điểm, chấm xanh = vị trí GPS.
  Widget _buildMiniMap(BuildContext context, PlaceSummary? place) {
    final center = _currentPos ??
        (place != null
            ? LatLng(place.lat, place.lng)
            : _mapCenter);
    final markers = <Marker>[
      if (place != null)
        Marker(
          point: LatLng(place.lat, place.lng),
          width: 30,
          height: 30,
          child: const Icon(
            Icons.location_on,
            color: AppColors.accentPink,
            size: 28,
          ),
        ),
      if (_currentPos != null &&
          (place == null ||
              haversineMeters(
                    _currentPos!.latitude,
                    _currentPos!.longitude,
                    place.lat,
                    place.lng,
                  ) >
                  100))
        Marker(
          point: _currentPos!,
          width: 20,
          height: 20,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          // mini-map chỉ còn dải nhỏ 96px — vị trí không quan
          // trọng ở bước 2, nhường chỗ cho ảnh preview to lên.
          height: 96,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 15,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.travelplanner.app',
                  ),
                  MarkerLayer(markers: markers),
                ],
              ),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _currentPos != null
                        ? 'Vị trí GPS của bạn'
                        : 'Vị trí địa điểm (chưa có GPS)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fallback khi không lấy được GPS: báo rõ + cho chọn điểm gần nhất
  /// bằng tay (mở sheet chọn địa điểm), không kẹt màn hình. Chỉ hiện
  /// khi đã đo xong mà không có vị trí (verified == false, không có
  /// khoảng cách đo được).
  Widget _buildGpsFallbackBanner(
    BuildContext context,
    List<String> placeNames,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
      child: Container(
        // gọn padding dọc (10/6 -> 6/2) để ảnh có thêm chỗ.
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.location_off_outlined,
                  size: 18,
                  color: Colors.orange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Không lấy được vị trí GPS — đang hiển thị vị trí địa điểm thay thế.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _openPlacePicker(placeNames),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Chọn điểm gần nhất'),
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
    final place = _activePlaceSummary(
      ref.watch(exploreProvider).places,
      _selectedPlace,
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: GestureDetector(
            onTap: () => _openPlacePicker(placeNames),
            child: Container(
              // gọn 60 -> 48px để ảnh preview có thêm chỗ.
              height: 48,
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
        const SizedBox(height: 8),
        _buildVerifyRow(context, place),
        _buildMiniMap(context, place),
        if (!_verifying &&
            _locationVerified == false &&
            _verifiedDistanceM == null)
          _buildGpsFallbackBanner(context, placeNames),
        // gọn 14 -> 8px để ảnh preview có thêm chỗ.
        const SizedBox(height: 8),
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
                        // Lưu bản sao ảnh check-in vào thư mục ứng dụng
                        // trên máy để xem lại sau.
                        _darkCircleButton(Icons.download, _downloadPhoto),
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
        // gọn 8 -> 4px để ảnh preview có thêm chỗ.
        const SizedBox(height: 4),
        // Đánh giá 5 sao & công khai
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
        const SizedBox(height: 4),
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
        // gọn 10 -> 6px để ảnh preview có thêm chỗ.
        const SizedBox(height: 6),
        Container(
          color: AppColors.surfaceBg(context),
          // gọn padding (12/20 -> 8/8) để ảnh có thêm chỗ.
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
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
                  onTap: _submitting ? null : () => _submitCheckin(activePlace),
                  child: Container(
                    // gọn 54 -> 48px để ảnh preview có thêm chỗ.
                    height: 48,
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
                      children: _submitting
                          ? [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Đang gửi...',
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                            ]
                          : [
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
        // nút tròn đáy gọn 54 -> 48px để ảnh có thêm chỗ.
        width: 48,
        height: 48,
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
