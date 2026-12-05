import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../auth/application/auth_provider.dart';
import '../application/trip_provider.dart';

class JoinTripScreen extends ConsumerStatefulWidget {
  const JoinTripScreen({super.key});

  @override
  ConsumerState<JoinTripScreen> createState() => _JoinTripScreenState();
}

class _JoinTripScreenState extends ConsumerState<JoinTripScreen> {
  final _codeCtrl = TextEditingController(text: 'HUE2026');

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userName = ref.watch(authProvider).user?.displayName ?? 'Bạn';
    return Scaffold(
      appBar: AppBar(title: const Text('Tham gia chuyến đi')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(LucideIcons.ticket, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            const Text(
              'Nhập mã mời chuyến đi',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 6),
            const Text(
              'Thử mã mẫu: HUE2026 hoặc mã bất kỳ từ 4 ký tự',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Mã mời',
                prefixIcon: Icon(LucideIcons.hash),
              ),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () async {
                final ok = await ref
                    .read(tripListProvider.notifier)
                    .joinByCode(_codeCtrl.text, userName);
                if (!context.mounted) return;
                if (!ok) {
                  showTopAppToast(context, 'Không tìm thấy chuyến đi với mã này');
                  return;
                }
                showTopAppToast(context, 'Đã tham gia chuyến đi');
                context.go('/trips');
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Tham gia ngay',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
