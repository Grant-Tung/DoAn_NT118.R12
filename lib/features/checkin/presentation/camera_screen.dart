import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../shared/widgets/app_toast.dart';

/// Camera trong app (Hình 14.20): dùng plugin `camera` + `image_picker` thật.
/// Khi chưa cấp quyền hoặc không mở được camera thì hiện đúng màn hình tắt quyền
/// kèm nút chọn ảnh từ thư viện làm fallback.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  static const _filterTabs = ['Du lịch', 'Màu máy', 'Film', 'Đen trắng'];
  static const _filterChips = ['Gốc', 'Biển', 'Đà Lạt', 'Phố cổ'];

  String _selectedTab = _filterTabs.first;
  String _selectedChip = _filterChips.first;

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _cameraIdx = 0;
  bool _initializing = true;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera([int index = 0]) async {
    setState(() {
      _initializing = true;
      _permissionDenied = false;
    });
    try {
      final cameras = _cameras.isEmpty ? await availableCameras() : _cameras;
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _initializing = false;
            _permissionDenied = true;
          });
        }
        return;
      }
      _cameras = cameras;
      _cameraIdx = index % cameras.length;
      final old = _controller;
      final ctrl = CameraController(
        cameras[_cameraIdx],
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await old?.dispose();
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _initializing = false;
      });
    } on CameraException catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _permissionDenied = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _permissionDenied = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      await _pickFromGallery();
      return;
    }
    try {
      final file = await ctrl.takePicture();
      if (mounted) context.pop(file.path);
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Không thể chụp ảnh: $e');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null && mounted) {
        context.pop(picked.path);
      }
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Không thể mở thư viện: $e');
    }
  }

  void _flipCamera() {
    if (_cameras.length < 2) {
      _initCamera(_cameraIdx);
      return;
    }
    _initCamera((_cameraIdx + 1) % _cameras.length);
  }

  ColorFilter? _activeFilter() {
    switch (_selectedChip) {
      case 'Biển':
        return const ColorFilter.mode(Color(0x2210A3FE), BlendMode.srcATop);
      case 'Đà Lạt':
        return const ColorFilter.mode(Color(0x22F59E0B), BlendMode.srcATop);
      case 'Phố cổ':
        return const ColorFilter.mode(Color(0x2878350F), BlendMode.srcATop);
      default:
        return null;
    }
  }

  IconData _chipIcon(String chip) => switch (chip) {
    'Gốc' => Icons.block,
    'Biển' => Icons.waves,
    'Đà Lạt' => Icons.terrain,
    'Phố cổ' => Icons.account_balance,
    _ => Icons.tune,
  };

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final hasPreview =
        !_permissionDenied && ctrl != null && ctrl.value.isInitialized;
    final filter = _activeFilter();

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: IconButton(
                icon: const Icon(Icons.close, size: 30, color: Colors.white),
                onPressed: () => context.pop(),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFF1A1A1A),
                    child: hasPreview
                        ? (filter != null
                            ? ColorFiltered(
                                colorFilter: filter,
                                child: CameraPreview(ctrl),
                              )
                            : CameraPreview(ctrl))
                        : _initializing
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              )
                            : _buildPermissionOffView(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _initCamera(_cameraIdx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A2A),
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
                          SizedBox(width: 8),
                          Text(
                            'Chọn máy ảnh',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_up,
                            size: 18,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  for (final tab in _filterTabs)
                    GestureDetector(
                      onTap: () => setState(() => _selectedTab = tab),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tab,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: _selectedTab == tab
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: _selectedTab == tab
                                    ? Colors.white
                                    : const Color(0xFF9CA3AF),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 2,
                              width: 28,
                              color: _selectedTab == tab
                                  ? Colors.white
                                  : Colors.transparent,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final chip in _filterChips)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedChip = chip),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedChip == chip
                                ? Colors.white
                                : const Color(0xFF2A2A2A),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _chipIcon(chip),
                                size: 18,
                                color: _selectedChip == chip
                                    ? Colors.black
                                    : const Color(0xFF9CA3AF),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                chip,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedChip == chip
                                      ? Colors.black
                                      : const Color(0xFF9CA3AF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _controlButton(
                    icon: Icons.image_outlined,
                    onTap: _pickFromGallery,
                  ),
                  GestureDetector(
                    onTap: _capturePhoto,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: hasPreview
                            ? Colors.white
                            : const Color(0xFF9CA3AF),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF2A2A2A),
                          width: 4,
                        ),
                      ),
                    ),
                  ),
                  _controlButton(
                    icon: Icons.flip_camera_ios_outlined,
                    onTap: _flipCamera,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionOffView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.videocam_off, size: 32, color: Colors.white),
        ),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'Quyền camera đang tắt. Bật trong Cài đặt, hoặc chọn ảnh từ thư viện.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.5, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(icon, size: 26, color: Colors.white),
      ),
    );
  }
}
