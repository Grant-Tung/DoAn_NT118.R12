import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/storage/prefs_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../auth/application/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // Lưới an toàn cuối: khôi phục phiên + chờ tối thiểu 900ms chạy song
    // song, tổng cộng tối đa ~6s — trong mọi trường hợp đều rời splash.
    // Trước đây restoreSession không try/catch + không timeout nên backend
    // không reachable là đứng yên ở splash mãi.
    try {
      await Future.wait([
        ref.read(authProvider.notifier).restoreSession(),
        Future<void>.delayed(const Duration(milliseconds: 900)),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {}
    if (!mounted) return;

    final prefs = ref.read(prefsServiceProvider);
    final auth = ref.read(authProvider);

    // Đã có phiên đăng nhập bền thì vào thẳng màn chính và tự vá cờ
    // onboarding/legal: người dùng cũ không bao giờ bị bắt xem lại
    // onboarding hay đăng nhập lại chỉ vì cờ bị mất.
    if (auth.user != null) {
      if (!prefs.onboardingDone) await prefs.setOnboardingDone(true);
      if (!prefs.legalAccepted) await prefs.setLegalAccepted(true);
      if (!mounted) return;
      context.go('/home');
    } else if (!prefs.onboardingDone) {
      context.go('/onboarding');
    } else if (!prefs.legalAccepted) {
      context.go('/legal');
    } else if (!auth.isAuthenticated) {
      context.go('/auth');
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Nền splash tối: icon status bar sáng.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GruntMascot(size: 120),
            const SizedBox(height: 20),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'TravelPlanner',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.wb_sunny_rounded, color: Color(0xFFFACC15), size: 18),
              ],
            ),
            const SizedBox(height: 16),
            const SizedBox(
              width: 160,
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: Color(0xFF334155),
                valueColor:
                    AlwaysStoppedAnimation<Color>(AppColors.primary),
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Đồng hành cùng bạn khám phá thế giới',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
