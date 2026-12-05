import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/storage/prefs_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.image,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final String image;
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
  // (Hình 13.10–13.13), dịch sang tiếng Việt:
  // "Build your own travel map" / "See where your friends went" /
  // "One plan, the whole crew" / "Found a good spot? Share it".
  static const _slides = [
    _OnboardingSlide(
      title: 'Tạo bản đồ du lịch riêng',
      description: 'Tự tạo bản đồ du lịch của riêng bạn cho chuyến đi tiếp theo',
      icon: LucideIcons.map,
      accentColor: AppColors.primary,
      image: AppImages.travelPlan,
    ),
    _OnboardingSlide(
      title: 'Xem bạn bè đã đi đâu',
      description: 'Cùng bạn bè lên kế hoạch, chia tiền và chia sẻ ảnh',
      icon: LucideIcons.users,
      accentColor: AppColors.accentPink,
      image: AppImages.friendsSea,
    ),
    _OnboardingSlide(
      title: 'Một kế hoạch, cả nhóm cùng đi',
      description: 'Tìm những địa điểm hot và check-in khi bạn đến nơi',
      icon: LucideIcons.compass,
      accentColor: AppColors.greenPin,
      image: AppImages.halong,
    ),
    _OnboardingSlide(
      title: 'Tìm được chỗ hay? Chia sẻ ngay',
      description: 'Chia sẻ địa điểm hay lên bản đồ bạn bè',
      icon: LucideIcons.map_pin,
      accentColor: AppColors.onboardingMidBlue,
      image: AppImages.hanoiLake,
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
      backgroundColor: AppColors.onboardingLightBlue,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finish,
                child: const Text(
                  'Bỏ qua',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 200,
                              height: 200,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: slide.accentColor.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 32,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: AppImage(
                                  path: slide.image,
                                  width: 200,
                                  height: 200,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 6,
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: slide.accentColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                child: Icon(
                                  slide.icon,
                                  size: 26,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 40),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.darkBackground,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.45,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SmoothPageIndicator(
                    controller: _controller,
                    count: _slides.length,
                    effect: const ExpandingDotsEffect(
                      activeDotColor: AppColors.primary,
                      dotColor: Color(0xFFCFE4F7),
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
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      isLast ? 'Bắt đầu' : 'Tiếp tục',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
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
