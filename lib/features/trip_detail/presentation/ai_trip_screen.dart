import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../../auth/application/auth_provider.dart';
import '../application/trip_provider.dart';
import '../data/trip_repository.dart';

/// Tạo lịch trình bằng AI (gọi `/v1/api/ai-trip-generations/stream` hoặc mock).
class AiTripScreen extends ConsumerStatefulWidget {
  const AiTripScreen({super.key});

  @override
  ConsumerState<AiTripScreen> createState() => _AiTripScreenState();
}

class _AiTripScreenState extends ConsumerState<AiTripScreen> {
  final _destCtrl = TextEditingController(text: 'Đà Lạt');
  int _days = 3;
  String _style = 'Ẩm thực & Chill';
  bool _generating = false;
  List<String> _generatedPreview = [];

  @override
  void dispose() {
    _destCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final dest = _destCtrl.text.trim();
    if (dest.isEmpty) return;
    setState(() {
      _generating = true;
      _generatedPreview = [];
    });

    try {
      final steps = await ref
          .read(tripRepositoryProvider)
          .generateAiTrip(destination: dest, days: _days, style: _style);
      await ref.read(authProvider.notifier).refreshUser();
      for (final s in steps) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        if (!mounted) return;
        setState(() => _generatedPreview = [..._generatedPreview, s]);
      }
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Tạo AI thất bại: $e');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tạo chuyến đi bằng AI')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Row(
            children: [
              PengooMascot(size: 48),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Nhập điểm đến & sở thích, Pengoo sẽ gợi ý lịch trình từng ngày cho bạn.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _destCtrl,
            decoration: const InputDecoration(labelText: 'Điểm đến *'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _style,
            items: const [
              DropdownMenuItem(
                value: 'Ẩm thực & Chill',
                child: Text('Ẩm thực & Chill'),
              ),
              DropdownMenuItem(
                value: 'Khám phá & Check-in',
                child: Text('Khám phá & Check-in'),
              ),
              DropdownMenuItem(
                value: 'Nghỉ dưỡng gia đình',
                child: Text('Nghỉ dưỡng gia đình'),
              ),
            ],
            onChanged: (v) => setState(() => _style = v ?? _style),
            decoration: const InputDecoration(labelText: 'Phong cách'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Số ngày:', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                onPressed: _days > 1 ? () => setState(() => _days--) : null,
                icon: const Icon(LucideIcons.minus),
              ),
              Text('$_days ngày', style: const TextStyle(fontWeight: FontWeight.w800)),
              IconButton(
                onPressed: () => setState(() => _days++),
                icon: const Icon(LucideIcons.plus),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _generating ? null : _generate,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            icon: const Icon(LucideIcons.sparkles),
            label: Text(_generating ? 'Đang tạo lịch trình...' : 'Tạo bằng AI'),
          ),
          if (_generatedPreview.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Xem trước lịch trình AI',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            ..._generatedPreview.map(
              (line) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.check_circle,
                    color: AppColors.greenPin,
                  ),
                  title: Text(line),
                ),
              ),
            ),
            if (!_generating)
              FilledButton(
                onPressed: () async {
                  final dest = _destCtrl.text.trim();
                  final trip = await ref
                      .read(tripListProvider.notifier)
                      .createTrip(
                        title: 'AI: $dest ${_days}N',
                        destinations: [dest],
                        dayCount: _days,
                        budgetLimitVnd: 5000000,
                      );
                  if (!context.mounted) return;
                  showTopAppToast(context, 'Đã lưu chuyến đi AI');
                  context.go('/trips/${trip.id}');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentPink,
                ),
                child: const Text('Lưu thành chuyến đi'),
              ),
          ],
        ],
      ),
    );
  }
}
