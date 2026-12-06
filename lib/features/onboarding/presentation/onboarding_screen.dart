import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/storage/prefs_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';

/// Poster quảng cáo của app gốc (Hình 13.10–13.13): nền trời xanh tràn
/// màn hình, khẩu hiệu tiếng Anh lớn, tem bưu chính các tỉnh / chip nổi
/// xung quanh và khung iPhone nghiêng chứa màn hình app.
/// Text tiếng Việt giữ nguyên nội dung từ P0 (dịch từ slogan gốc).
class _OnboardingSlide {
  const _OnboardingSlide({
    required this.headlineEn,
    required this.title,
    required this.description,
    required this.image,
    required this.chips,
  });

  final String headlineEn;
  final String title;
  final String description;
  final String image;
  final List<_FloatChip> chips;
}

class _FloatChip {
  const _FloatChip({
    required this.label,
    required this.icon,
    required this.color,
    this.top,
    this.bottom,
    required this.left,
    required this.angle,
  });

  final String label;
  final IconData icon;
  final Color color;
  final double? top;
  final double? bottom;
  final double? left;
  final double angle;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  // Đúng 4 slide theo mục 3.1 đặc tả, text theo slogan gốc trong APK
  // (Hình 13.10–13.13): "Build your own travel map" /
  // "See where your friends went" / "One plan, the whole crew" /
  // "Found a good spot? Share it".
  static const _slides = [
    _OnboardingSlide(
      headlineEn: 'Build your own\ntravel map',
      title: 'Tạo bản đồ du lịch riêng',
      description: 'Tự tạo bản đồ du lịch của riêng bạn cho chuyến đi tiếp theo',
      image: AppImages.travelPlan,
      chips: [
        _FloatChip(
          label: 'Hà Giang',
          icon: LucideIcons.map_pin,
          color: Color(0xFF2563EB),
          top: 18,
          left: 0,
          angle: -0.12,
        ),
        _FloatChip(
          label: 'Hội An',
          icon: LucideIcons.map_pin,
          color: Color(0xFFD97706),
          top: 96,
          left: 0,
          angle: 0.08,
        ),
        _FloatChip(
          label: 'Đà Lạt',
          icon: LucideIcons.map_pin,
          color: Color(0xFF7C3AED),
          top: 178,
          left: 0,
          angle: -0.06,
        ),
        _FloatChip(
          label: 'Phú Quốc',
          icon: LucideIcons.map_pin,
          color: Color(0xFFDC2626),
          top: 258,
          left: 0,
          angle: 0.1,
        ),
        _FloatChip(
          label: '18/34 provinces',
          icon: LucideIcons.map_pin,
          color: Color(0xFFDC2626),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineEn: 'See where\nyour friends went',
      title: 'Xem bạn bè đã đi đâu',
      description: 'Cùng bạn bè lên kế hoạch, chia tiền và chia sẻ ảnh',
      image: AppImages.friendsSea,
      chips: [
        _FloatChip(
          label: 'Cafe',
          icon: LucideIcons.coffee,
          color: Color(0xFF92400E),
          top: 60,
          left: 0,
          angle: -0.1,
        ),
        _FloatChip(
          label: 'Beach',
          icon: LucideIcons.tree_palm,
          color: Color(0xFF2563EB),
          top: 140,
          left: 0,
          angle: 0.08,
        ),
        _FloatChip(
          label: 'Hidden gem',
          icon: LucideIcons.gem,
          color: Color(0xFFDC2626),
          top: 220,
          left: 0,
          angle: -0.08,
        ),
        _FloatChip(
          label: 'Friends map',
          icon: LucideIcons.users,
          color: Color(0xFF0F766E),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineEn: 'One plan,\nthe whole crew',
      title: 'Một kế hoạch, cả nhóm cùng đi',
      description: 'Tìm những địa điểm hot và check-in khi bạn đến nơi',
      image: AppImages.halong,
      chips: [
        _FloatChip(
          label: 'Itinerary',
          icon: LucideIcons.calendar_days,
          color: Color(0xFFDC2626),
          top: 40,
          left: 0,
          angle: -0.08,
        ),
        _FloatChip(
          label: 'Split bills',
          icon: LucideIcons.wallet,
          color: Color(0xFF92400E),
          top: 120,
          left: 0,
          angle: 0.06,
        ),
        _FloatChip(
          label: 'Save memory',
          icon: LucideIcons.image,
          color: Color(0xFF7C3AED),
          top: 200,
          left: 0,
          angle: -0.06,
        ),
        _FloatChip(
          label: "Everyone's in",
          icon: LucideIcons.users,
          color: Color(0xFF0F766E),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineEn: 'Found a good spot?\nShare it',
      title: 'Tìm được chỗ hay? Chia sẻ ngay',
      description: 'Chia sẻ địa điểm hay lên bản đồ bạn bè',
      image: AppImages.hanoiLake,
      chips: [
        // Chip phải (top: 70, right: 0) đè lên khung ảnh trên màn hẹp —
        // chuyển sang trái như các chip trái ở slide 1–3 (đã sửa tương
        // tự cho 4 badge phải ở BAO-CAO-TEST-2 lỗi 3).
        _FloatChip(
          label: 'You have to go here!',
          icon: LucideIcons.message_circle,
          color: Color(0xFF2563EB),
          top: 70,
          left: 0,
          angle: 0.06,
        ),
        _FloatChip(
          label: 'Your friends',
          icon: LucideIcons.heart,
          color: Color(0xFFDC2626),
          bottom: 0,
          left: null,
          angle: 0,
        ),
        _FloatChip(
          label: 'Rừng Tràm Trà Sư',
          icon: LucideIcons.trees,
          color: Color(0xFF15803D),
          top: 210,
          left: 0,
          angle: -0.08,
        ),
      ],
    ),
  ];

  Future<void> _finish() async {
    await ref.read(prefsServiceProvider).setOnboardingDone(true);
    if (!mounted) return;
    context.go('/legal');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _slides.length - 1;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8ED0F9), Color(0xFF4FB2F2), Color(0xFF2E9BE6)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Mây trắng trang trí nền poster.
              Positioned(
                top: 120,
                left: -40,
                child: _Cloud(width: 180, height: 54),
              ),
              Positioned(
                top: 320,
                right: -50,
                child: _Cloud(width: 200, height: 60),
              ),
              Positioned(
                bottom: 150,
                left: -30,
                child: _Cloud(width: 150, height: 46),
              ),
              Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _finish,
                      child: const Text(
                        'Bỏ qua',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _slides.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) =>
                          _PosterSlide(slide: _slides[i]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SmoothPageIndicator(
                          controller: _controller,
                          count: _slides.length,
                          effect: const ExpandingDotsEffect(
                            activeDotColor: Colors.white,
                            dotColor: Color(0x99FFFFFF),
                            dotHeight: 8,
                            dotWidth: 8,
                            expansionFactor: 3,
                          ),
                        ),
                        FilledButton(
                          onPressed: () {
                            if (isLast) {
                              _finish();
                            } else {
                              _controller.nextPage(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.darkBackground,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 26,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Text(
                            isLast ? 'Bắt đầu' : 'Tiếp tục',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cloud extends StatelessWidget {
  const _Cloud({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}

/// Một poster: khẩu hiệu tiếng Anh lớn + khung iPhone chứa ảnh + chip
/// nổi + tiêu đề/mô tả tiếng Việt bên dưới.
class _PosterSlide extends StatelessWidget {
  const _PosterSlide({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final phoneHeight = math.min(constraints.maxHeight * 0.52, 400.0);
        final phoneWidth = phoneHeight * 0.52;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          // Cuộn dọc khi nội dung vượt viewport (màn thấp / cỡ chữ lớn):
          // khi vừa màn thì không cuộn, hiển thị y như cũ.
          child: SingleChildScrollView(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    slide.headlineEn,
                    style: const TextStyle(
                      fontSize: 34,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          color: Colors.black12,
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  // +52: dải trống dưới khung để đặt badge phải (bottom: 0)
                  // — badge cao ~33px nên còn ~19px trống, không đè khung.
                  height: phoneHeight + 52,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    children: [
                      // Khung iPhone nghiêng nhẹ.
                      Transform.rotate(
                        angle: -0.03,
                        child: Container(
                          width: phoneWidth,
                          height: phoneHeight,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(36),
                            border: Border.all(color: Colors.black, width: 6),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 24,
                                offset: Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(30),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                AppImage(path: slide.image),
                                // Thanh trạng thái + thanh nav giả trong khung.
                                Positioned(
                                  top: 10,
                                  left: 0,
                                  right: 0,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(left: 12),
                                        child: Text(
                                          '9:41',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black45,
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(
                                              Icons.wifi,
                                              size: 12,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 3),
                                            Icon(
                                              Icons.battery_full,
                                              size: 13,
                                              color: Colors.white,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withValues(alpha: 0.45),
                                        ],
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        const Icon(
                                          LucideIcons.house,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                        const Icon(
                                          LucideIcons.map,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                        Container(
                                          width: 30,
                                          height: 30,
                                          decoration: const BoxDecoration(
                                            color: AppColors.accentPink,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            LucideIcons.plus,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                        const Icon(
                                          LucideIcons.message_circle,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                        const Icon(
                                          LucideIcons.user,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Chip/tem nổi quanh khung điện thoại.
                      for (final chip in slide.chips)
                        Positioned(
                          top: chip.top,
                          bottom: chip.bottom,
                          left: chip.left,
                          right: chip.left == null ? 0 : null,
                          child: Transform.rotate(
                            angle: chip.angle,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: chip.color.withValues(alpha: 0.45),
                                  width: 1.5,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(chip.icon, size: 15, color: chip.color),
                                  const SizedBox(width: 5),
                                  Text(
                                    chip.label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: chip.color,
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
                const SizedBox(height: 12),
                Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  slide.description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
