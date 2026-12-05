import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../auth/application/auth_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';

/// Màn Thêm chi phí theo đúng Hình 14.14 (mục 14.7):
/// Số tiền * (VND), Mô tả *, Nhóm chi phí *, Ngày chi, Chia với *, Quét hóa đơn, Thêm chi tiêu.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, this.tripId});

  final String? tripId;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  static const _categories = [
    'Ăn uống',
    'Di chuyển',
    'Lưu trú',
    'Hoạt động',
    'Mua sắm',
    'Khác',
  ];

  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _category = 'Ăn uống';
  bool _splitWithGroup = false;
  String? _selectedTripId;

  bool get _canSubmit =>
      (int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) > 0 &&
      _descCtrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripListProvider);
    final hasExplicitTrip = widget.tripId != null && widget.tripId!.isNotEmpty;
    final defaultTripId = pickNearestUpcomingOrActiveTrip(trips)?.id;
    final targetTripId = hasExplicitTrip
        ? widget.tripId
        : (_selectedTripId != null && trips.any((t) => t.id == _selectedTripId)
              ? _selectedTripId
              : defaultTripId);

    return Scaffold(
      appBar: AppBar(title: const Text('Thêm chi phí')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!hasExplicitTrip) ...[
            if (trips.isEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chưa có chuyến đi nào',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hãy tạo chuyến đi trước để gắn khoản chi tiêu này.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () =>
                          context.pushReplacement('/trips/create'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentPink,
                      ),
                      icon: const Icon(LucideIcons.route, size: 16),
                      label: const Text('Tạo chuyến đi ngay'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ] else ...[
              DropdownButtonFormField<String>(
                key: ValueKey('trip_select_$targetTripId'),
                initialValue: targetTripId,
                decoration: const InputDecoration(labelText: 'Chuyến đi *'),
                items: trips
                    .map(
                      (t) => DropdownMenuItem(
                        value: t.id,
                        child: Text(
                          '${t.title} · ${t.dateRangeLabel}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedTripId = v),
              ),
              const SizedBox(height: 12),
            ],
          ],
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Số tiền *',
              suffixText: 'VND',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Mô tả *'),
          ),
          const SizedBox(height: 14),
          const Text(
            'Nhóm chi phí *',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _categories.map((c) {
              final selected = _category == c;
              return ChoiceChip(
                label: Text(c),
                selected: selected,
                selectedColor: AppColors.primary.withValues(alpha: 0.16),
                onSelected: (_) => setState(() => _category = c),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(LucideIcons.calendar),
            title: Text('Ngày chi'),
            subtitle: Text('Hôm nay'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _splitWithGroup,
            onChanged: (v) => setState(() => _splitWithGroup = v),
            title: const Text('Chia với *'),
            subtitle: Text(
              _splitWithGroup ? 'Chia đều nhóm' : 'Mặc định: Chỉ mình bạn',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _amountCtrl.text = '245000';
                _descCtrl.text = 'Hóa đơn quán ăn (OCR mock)';
                _category = 'Ăn uống';
              });
              showTopAppToast(context, 'Đã quét hóa đơn mẫu');
            },
            icon: const Icon(LucideIcons.scan_line),
            label: const Text('Quét hóa đơn'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _canSubmit && targetTripId != null
                ? () async {
                    final amount = int.parse(
                      _amountCtrl.text.replaceAll(RegExp(r'\D'), ''),
                    );
                    final me =
                        ref.read(authProvider).user?.displayName ?? 'Bạn';
                    try {
                      await ref.read(tripListProvider.notifier).addExpense(
                        targetTripId,
                        TripExpense(
                          id: 'e_${DateTime.now().millisecondsSinceEpoch}',
                          title: _descCtrl.text.trim(),
                          category: _category,
                          amountVnd: amount,
                          paidBy: me,
                          dateLabel: 'Hôm nay',
                          splitWith: _splitWithGroup
                              ? [me, 'Kim', 'Linh']
                              : [me],
                        ),
                      );
                      if (!context.mounted) return;
                      showTopAppToast(context, 'Đã thêm chi tiêu');
                      context.pop();
                    } catch (e) {
                      if (context.mounted) {
                        showTopAppToast(context, 'Lưu chi tiêu thất bại: $e');
                      }
                    }
                  }
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.greenPin,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: const Text(
              'Thêm chi tiêu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
