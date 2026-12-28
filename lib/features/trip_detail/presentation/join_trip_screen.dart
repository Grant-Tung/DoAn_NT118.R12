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
  final _codeCtrl = TextEditingController();
  bool _joining = false;

  static const _sampleCodes = ['DALAT2026', 'QTRI2026', 'HNFOOD26', 'HUE2026'];

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(String userName) async {
    if (_joining) return;
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) {
      showTopAppToast(context, 'Vui lòng nhập mã mời');
      return;
    }
    setState(() => _joining = true);
    final ok = await ref
        .read(tripListProvider.notifier)
        .joinByCode(raw, userName);
    if (!mounted) return;
    setState(() => _joining = false);
    if (!ok) {
      showTopAppToast(context, 'Không tìm thấy chuyến đi với mã này');
      return;
    }
    showTopAppToast(context, 'Đã tham gia chuyến đi');
    context.go('/trips');
  }

  @override
  Widget build(BuildContext context) {
    final userName = ref.watch(authProvider).user?.displayName ?? 'Bạn';
    return Scaffold(
      appBar: AppBar(title: const Text('Tham gia chuyến đi')),
      body: SafeArea(
        top: false,
        child: Padding(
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
                'Nhập mã mời hoặc dán liên kết chia sẻ từ chuyến đi',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(userName),
                decoration: const InputDecoration(
                  labelText: 'Mã mời',
                  hintText: 'VD: DALAT2026',
                  prefixIcon: Icon(LucideIcons.hash),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final sample in _sampleCodes)
                    ActionChip(
                      label: Text(sample, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        _codeCtrl.text = sample;
                        setState(() {});
                      },
                    ),
                ],
              ),
              const Spacer(),
              FilledButton(
                onPressed: _joining ? null : () => _submit(userName),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: _joining
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Tham gia ngay',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
