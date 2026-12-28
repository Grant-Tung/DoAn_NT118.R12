import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../../shared/widgets/sky_background.dart';
import '../application/auth_provider.dart';

/// Màn hình đăng nhập: Google, Apple và "Bỏ qua đăng nhập".
/// 2 TextField duy nhất trong file ("Tài khoản hoặc email" + "Mật khẩu")
/// nằm trong sheet đăng nhập tài khoản demo (_openDemoLoginSheet) —
/// GIỮ NGUYÊN, không xóa. Sheet này gọi AuthNotifier.login() ->
/// AuthRepository.loginWithEmail().
class AuthScreen extends ConsumerWidget {
  const AuthScreen({super.key});

  Future<void> _googleLogin(BuildContext context, WidgetRef ref) async {
    final ok = await ref.read(authProvider.notifier).loginWithGoogle();
    if (ok && context.mounted) context.go('/home');
  }

  /// Luồng Apple ID của bản demo: sheet xác nhận ngắn (tên + email che
  /// một phần) rồi vào thẳng tài khoản demo Công Tùng như đăng nhập
  /// 1 chạm.
  void _appleLogin(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.apple, size: 40),
              const SizedBox(height: 10),
              Text(
                'Đăng nhập bằng Apple ID',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'TravelPlanner sẽ dùng tên và email của bạn để tạo tài khoản.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border(ctx)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundImage: AssetImage(
                        'assets/images/profile_cong_tung.png',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Công Tùng',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary(ctx),
                            ),
                          ),
                          Text(
                            'c•••g@icloud.com',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.face, size: 22),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  final ok = await ref
                      .read(authProvider.notifier)
                      .loginWithApple();
                  if (ok && context.mounted) context.go('/home');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.isDark(ctx)
                      ? Colors.white
                      : AppColors.ink,
                  foregroundColor: AppColors.isDark(ctx)
                      ? AppColors.ink
                      : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: const Text(
                  'Tiếp tục',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hủy'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _skipLogin(BuildContext context, WidgetRef ref) async {
    await ref.read(authProvider.notifier).skipLogin();
    if (context.mounted) context.go('/home');
  }

  void _openDemoLoginSheet(BuildContext context, WidgetRef ref) {
    final userCtrl = TextEditingController(text: 'tung');
    final passCtrl = TextEditingController(text: 'demo1234');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Đăng nhập tài khoản demo',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final acc in const ['tung', 'kimdidau', 'matchaa'])
                  ActionChip(
                    label: Text(acc),
                    onPressed: () {
                      userCtrl.text = '$acc@demo.local';
                      passCtrl.text = 'demo1234';
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: userCtrl,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Tài khoản hoặc email',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Mật khẩu'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final email = userCtrl.text.trim();
                final password = passCtrl.text.trim();
                Navigator.pop(ctx);
                final ok = await ref
                    .read(authProvider.notifier)
                    .login(email, password);
                if (ok && context.mounted) context.go('/home');
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Đăng nhập',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    return Scaffold(
      // Bọc scroll để màn Auth không tràn khi báo lỗi
      // dài hoặc ở màn hình nhỏ. IntrinsicHeight + minHeight giữ nguyên
      // bố cục cũ (2 Spacer đẩy mascot/btn về giữa và đáy) khi nội dung
      // vừa màn hình, và cho cuộn khi nội dung vượt màn hình.
      body: SkyBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: auth.isLoading
                                ? null
                                : () => _skipLogin(context, ref),
                            child: const Text(
                              'Bỏ qua đăng nhập',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Center(child: GruntMascot(size: 112)),
                        const SizedBox(height: 18),
                        Text(
                          'TravelPlanner',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Đồng hành cùng bạn khám phá thế giới',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        if (auth.errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            auth.errorMessage!,
                            textAlign: TextAlign.center,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.dangerRed),
                          ),
                        ],
                        const Spacer(),
                        if (auth.isLoading)
                          const Center(child: CircularProgressIndicator())
                        else ...[
                          ElevatedButton.icon(
                            onPressed: () => _googleLogin(context, ref),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.cardBg(context),
                              foregroundColor: AppColors.textPrimary(context),
                              elevation: AppColors.isDark(context) ? 0 : 2,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                                side: BorderSide(
                                  color: AppColors.border(context),
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.g_mobiledata, size: 28),
                            label: const Text(
                              'Tiếp tục với Google',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _appleLogin(context, ref),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.isDark(context)
                                  ? Colors.white
                                  : AppColors.ink,
                              foregroundColor: AppColors.isDark(context)
                                  ? AppColors.ink
                                  : Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            icon: const Icon(Icons.apple, size: 22),
                            label: const Text(
                              'Tiếp tục với Apple',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _openDemoLoginSheet(context, ref),
                            child: const Text(
                              'Đăng nhập tài khoản demo (tung)',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
