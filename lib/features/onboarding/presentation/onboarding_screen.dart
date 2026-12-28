import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/storage/prefs_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';

/// Slide giới thiệu giản dị: một ảnh bo góc, một tiêu đề và một mô tả
/// ngắn cho mỗi ý chính của app. Mọi chữ hiển thị có cặp Việt/Anh và
/// chọn theo ngôn ngữ đã chọn (locale khác tiếng Việt dùng tiếng Anh,
/// cùng cách fallback của AppStrings) — không trộn hai ngôn ngữ.
class _OnboardingSlide {
  const _OnboardingSlide({
    required this.titleVi,
    required this.titleEn,
    required this.descriptionVi,
    required this.descriptionEn,
    required this.image,
  });

  final String titleVi;
  final String titleEn;
  final String descriptionVi;
  final String descriptionEn;
  final String image;

  String title(bool isVi) => isVi ? titleVi : titleEn;
  String description(bool isVi) => isVi ? descriptionVi : descriptionEn;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  // Đúng 4 slide theo câu chuyện chính của app: lên kế hoạch chuyến,
  // bạn bè cùng tham gia/chia tiền, Map gợi ý quán, chia sẻ/review.
  static const _slides = [
    _OnboardingSlide(
      titleVi: 'Lên kế hoạch cho chuyến đi',
      titleEn: 'Plan your trip',
      descriptionVi:
          'Thêm địa điểm, lịch trình và chi phí vào một chuyến đi '
          'để dễ theo dõi.',
      descriptionEn:
          'Put places, your itinerary and costs in one trip so '
          'everything is easy to follow.',
      image: AppImages.travelPlan,
    ),
    _OnboardingSlide(
      titleVi: 'Rủ bạn bè cùng tham gia',
      titleEn: 'Bring friends along',
      descriptionVi:
          'Cùng xem lịch trình, chia tiền rõ ràng và biết ai đang '
          'tham gia chuyến đi.',
      descriptionEn:
          'Share the itinerary, split costs clearly and see who '
          'is joining the trip.',
      image: AppImages.friendsSea,
    ),
    _OnboardingSlide(
      titleVi: 'Tìm quán hay trên bản đồ',
      titleEn: 'Find good places on the map',
      descriptionVi: 'Xem gợi ý quán ăn và địa điểm gần nơi bạn sắp đến.',
      descriptionEn:
          'See suggested restaurants and places near where you '
          'are going.',
      image: AppImages.coffee,
    ),
    _OnboardingSlide(
      titleVi: 'Chia sẻ và viết đánh giá',
      titleEn: 'Share and review places',
      descriptionVi:
          'Đăng ảnh, kể lại trải nghiệm và giúp bạn bè chọn chỗ '
          'đi tiếp theo.',
      descriptionEn:
          'Post photos, share your experience and help friends '
          'choose where to go next.',
      image: AppImages.hoiAnLanterns,
    ),
  ];

  Future<void> _finish() async {
    await ref.read(prefsServiceProvider).setOnboardingDone(true);
    if (!mounted) return;
    context.go('/auth');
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
    final isDark = AppColors.isDark(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.screenBg(context),
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _finish,
                  child: Text(
                    AppStrings.of(context, 'skipLabel'),
                    style: TextStyle(
                      color: isDark
                          ? AppColors.primaryBrand
                          : AppColors.primaryFilled,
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
                      _SimpleSlide(slide: _slides[i], isVi: isVi),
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
                      effect: ExpandingDotsEffect(
                        activeDotColor: AppColors.primaryFilled,
                        dotColor: isDark
                            ? AppColors.darkTextSecondary.withValues(
                                alpha: 0.45,
                              )
                            : AppColors.textMuted.withValues(alpha: 0.35),
                        dotHeight: 8,
                        dotWidth: 8,
                        expansionFactor: 3,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Flexible(
                      child: FilledButton(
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
                          backgroundColor: AppColors.primaryFilled,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppColors.buttonRadius,
                            ),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isLast
                                ? AppStrings.of(context, 'getStarted')
                                : AppStrings.of(context, 'continueLabel'),
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một slide: ảnh bo góc 16, tiêu đề, mô tả ngắn. Không chip/badge nổi
/// nên không tràn ngang ở màn hẹp 320px; cuộn dọc dự phòng cho màn
/// thấp hoặc cỡ chữ lớn.
class _SimpleSlide extends StatelessWidget {
  const _SimpleSlide({required this.slide, required this.isVi});

  final _OnboardingSlide slide;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: AppImage(
              path: slide.image,
              width: double.infinity,
              height: double.infinity,
              borderRadius: AppColors.cardRadius,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            slide.title(isVi),
            style: TextStyle(
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            slide.description(isVi),
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
