import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/storage/prefs_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';

/// Slide giới thiệu: nền trời xanh tràn màn hình, khẩu hiệu lớn,
/// tem bưu chính các tỉnh / chip nổi xung quanh và khung điện thoại
/// nghiêng chứa màn hình app. Mọi chữ hiển thị có cặp Việt/Anh và
/// chọn theo ngôn ngữ đã chọn (locale khác tiếng Việt dùng tiếng Anh,
/// cùng cách fallback của AppStrings) — không trộn hai ngôn ngữ.
class _OnboardingSlide {
  const _OnboardingSlide({
    required this.headlineVi,
    required this.headlineEn,
    required this.titleVi,
    required this.titleEn,
    required this.descriptionVi,
    required this.descriptionEn,
    required this.image,
    required this.chips,
  });

  final String headlineVi;
  final String headlineEn;
  final String titleVi;
  final String titleEn;
  final String descriptionVi;
  final String descriptionEn;
  final String image;
  final List<_FloatChip> chips;

  String headline(bool isVi) => isVi ? headlineVi : headlineEn;
  String title(bool isVi) => isVi ? titleVi : titleEn;
  String description(bool isVi) => isVi ? descriptionVi : descriptionEn;
}

class _FloatChip {
  const _FloatChip({
    required this.labelVi,
    required this.labelEn,
    required this.icon,
    required this.color,
    this.top,
    this.bottom,
    required this.left,
    required this.angle,
  });

  final String labelVi;
  final String labelEn;
  final IconData icon;

  String label(bool isVi) => isVi ? labelVi : labelEn;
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

  // Đúng 4 slide, khẩu hiệu theo ngôn ngữ đã chọn (Việt/Anh).
  static const _slides = [
    _OnboardingSlide(
      headlineVi: 'Tự tạo\nbản đồ du lịch',
      headlineEn: 'Build your own\ntravel map',
      titleVi: 'Tạo bản đồ du lịch riêng',
      titleEn: 'Create your own travel map',
      descriptionVi: 'Tự tạo bản đồ du lịch của riêng bạn cho chuyến đi tiếp theo',
      descriptionEn: 'Build your own travel map for your next trip',
      image: AppImages.travelPlan,
      chips: [
        _FloatChip(
          labelVi: 'Hà Giang',
          labelEn: 'Hà Giang',
          icon: LucideIcons.map_pin,
          color: Color(0xFF2563EB),
          top: 18,
          left: 0,
          angle: -0.12,
        ),
        _FloatChip(
          labelVi: 'Hội An',
          labelEn: 'Hội An',
          icon: LucideIcons.map_pin,
          color: Color(0xFFD97706),
          top: 96,
          left: 0,
          angle: 0.08,
        ),
        _FloatChip(
          labelVi: 'Đà Lạt',
          labelEn: 'Đà Lạt',
          icon: LucideIcons.map_pin,
          color: Color(0xFF7C3AED),
          top: 178,
          left: 0,
          angle: -0.06,
        ),
        _FloatChip(
          labelVi: 'Phú Quốc',
          labelEn: 'Phú Quốc',
          icon: LucideIcons.map_pin,
          color: Color(0xFFDC2626),
          top: 258,
          left: 0,
          angle: 0.1,
        ),
        _FloatChip(
          labelVi: '18/34 tỉnh',
          labelEn: '18/34 provinces',
          icon: LucideIcons.map_pin,
          color: Color(0xFFDC2626),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineVi: 'Xem bạn bè\nđã đi đâu',
      headlineEn: 'See where\nyour friends went',
      titleVi: 'Xem bạn bè đã đi đâu',
      titleEn: 'See where your friends went',
      descriptionVi: 'Cùng bạn bè lên kế hoạch, chia tiền và chia sẻ ảnh',
      descriptionEn: 'Plan together, split costs and share photos with friends',
      image: AppImages.friendsSea,
      chips: [
        _FloatChip(
          labelVi: 'Cà phê',
          labelEn: 'Cafe',
          icon: LucideIcons.coffee,
          color: Color(0xFF92400E),
          top: 60,
          left: 0,
          angle: -0.1,
        ),
        _FloatChip(
          labelVi: 'Bãi biển',
          labelEn: 'Beach',
          icon: LucideIcons.tree_palm,
          color: Color(0xFF2563EB),
          top: 140,
          left: 0,
          angle: 0.08,
        ),
        _FloatChip(
          labelVi: 'Chỗ hay ít người biết',
          labelEn: 'Hidden gem',
          icon: LucideIcons.gem,
          color: Color(0xFFDC2626),
          top: 220,
          left: 0,
          angle: -0.08,
        ),
        _FloatChip(
          labelVi: 'Bản đồ bạn bè',
          labelEn: 'Friends map',
          icon: LucideIcons.users,
          color: Color(0xFF0F766E),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineVi: 'Một kế hoạch,\ncả nhóm cùng đi',
      headlineEn: 'One plan,\nthe whole crew',
      titleVi: 'Một kế hoạch, cả nhóm cùng đi',
      titleEn: 'One plan, the whole crew',
      descriptionVi: 'Tìm những địa điểm hot và check-in khi bạn đến nơi',
      descriptionEn: 'Find hot places and check in when you arrive',
      image: AppImages.halong,
      chips: [
        _FloatChip(
          labelVi: 'Lịch trình',
          labelEn: 'Itinerary',
          icon: LucideIcons.calendar_days,
          color: Color(0xFFDC2626),
          top: 40,
          left: 0,
          angle: -0.08,
        ),
        _FloatChip(
          labelVi: 'Chia tiền',
          labelEn: 'Split bills',
          icon: LucideIcons.wallet,
          color: Color(0xFF92400E),
          top: 120,
          left: 0,
          angle: 0.06,
        ),
        _FloatChip(
          labelVi: 'Lưu kỷ niệm',
          labelEn: 'Save memory',
          icon: LucideIcons.image,
          color: Color(0xFF7C3AED),
          top: 200,
          left: 0,
          angle: -0.06,
        ),
        _FloatChip(
          labelVi: 'Cả nhóm cùng đi',
          labelEn: 'Everyone\'s in',
          icon: LucideIcons.users,
          color: Color(0xFF0F766E),
          bottom: 0,
          left: null,
          angle: 0,
        ),
      ],
    ),
    _OnboardingSlide(
      headlineVi: 'Tìm được chỗ hay?\nChia sẻ ngay',
      headlineEn: 'Found a good spot?\nShare it',
      titleVi: 'Tìm được chỗ hay? Chia sẻ ngay',
      titleEn: 'Found a good spot? Share it',
      descriptionVi: 'Chia sẻ địa điểm hay lên bản đồ bạn bè',
      descriptionEn: 'Share great places on your friends map',
      image: AppImages.hanoiLake,
      chips: [
        // Chip phải (top: 70, right: 0) đè lên khung ảnh trên màn hẹp
        // chuyển sang trái như các chip trái ở slide 1–3 (đã sửa tương
        // tự cho 4 badge phải).
        _FloatChip(
          labelVi: 'Bạn phải đến đây!',
          labelEn: 'You have to go here!',
          icon: LucideIcons.message_circle,
          color: Color(0xFF2563EB),
          top: 70,
          left: 0,
          angle: 0.06,
        ),
        _FloatChip(
          labelVi: 'Bạn bè của bạn',
          labelEn: 'Your friends',
          icon: LucideIcons.heart,
          color: Color(0xFFDC2626),
          bottom: 0,
          left: null,
          angle: 0,
        ),
        _FloatChip(
          labelVi: 'Rừng Tràm Trà Sư',
          labelEn: 'Rừng Tràm Trà Sư',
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
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    // Nền trời xanh đậm: icon status bar sáng cho dễ đọc.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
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
                      child: Text(
                        AppStrings.of(context, 'skipLabel'),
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
                          _PosterSlide(slide: _slides[i], isVi: isVi),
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
                            isLast
                              ? AppStrings.of(context, 'getStarted')
                              : AppStrings.of(context, 'continueLabel'),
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

/// Một poster: khẩu hiệu lớn + khung iPhone chứa ảnh + chip nổi +
/// tiêu đề/mô tả bên dưới, tất cả cùng ngôn ngữ đã chọn.
class _PosterSlide extends StatelessWidget {
  const _PosterSlide({required this.slide, required this.isVi});

  final _OnboardingSlide slide;
  final bool isVi;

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
                    slide.headline(isVi),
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
                                    chip.label(isVi),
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
                  slide.title(isVi),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  slide.description(isVi),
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
