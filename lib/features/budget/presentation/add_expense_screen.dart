import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/config/api_config.dart';
import '../../../core/offline/offline_cache.dart';
import '../../../core/offline/offline_provider.dart';
import '../../../core/offline/offline_queue.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../auth/application/auth_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../data/receipt_scan_repository.dart';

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
  bool _scanning = false;
  String? _scanMessage;
  int _scanCount = 0;

  bool get _canSubmit =>
      (int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) > 0 &&
      _descCtrl.text.trim().isNotEmpty;

  Future<void> _pickAndScan(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() => _scanning = true);
    try {
      final scan = await ref
          .read(receiptScanRepositoryProvider)
          .scanReceipt(picked);
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanCount++;
        // Backend hiện là MOCK OCR: không đọc được số tiền/thông tin nào
        // nên KHÔNG tự điền form — người dùng nhập tay số tiền.
        _scanMessage = scan.hasOcrResult
            ? 'Đã quét hóa đơn, nhận diện được số tiền — kiểm tra lại rồi lưu nhé.'
            : 'Đã lưu ảnh hóa đơn (OCR chưa đọc được số tiền) — nhập tay số tiền nhé.';
      });
      showTopAppToast(context, _scanMessage!);
    } catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      showTopAppToast(context, 'Quét hóa đơn thất bại: $e');
    }
  }

  void _openScanSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: const Text('Chụp ảnh hóa đơn'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndScan(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.image),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndScan(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showScanHistory() async {
    List<ReceiptScan> scans = const [];
    String? error;
    try {
      scans = await ref.read(receiptScanRepositoryProvider).getMyScans();
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lịch sử quét hóa đơn'),
        content: SizedBox(
          width: double.maxFinite,
          child: error != null
              ? Text('Không tải được lịch sử: $error')
              : scans.isEmpty
                  ? const Text('Chưa có hóa đơn nào được quét.')
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: scans.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final s = scans[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(LucideIcons.receipt),
                          title: Text(
                            s.hasOcrResult
                                ? 'Đã đọc: ${s.amountMinor} VND'
                                : 'Chưa đọc được số tiền (MOCK OCR)',
                          ),
                          subtitle: Text(
                            [
                              if (s.dateLabel.isNotEmpty) s.dateLabel,
                              if (s.note != null) s.note!,
                            ].join(' · '),
                          ),
                        );
                      },
                    ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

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
            onPressed: _scanning ? null : _openScanSheet,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.scan_line),
            label: Text(_scanning ? 'Đang quét...' : 'Quét hóa đơn'),
          ),
          if (_scanMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.info, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _scanMessage!,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_scanCount > 0) ...[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _showScanHistory,
                child: Text('Lịch sử quét ($_scanCount)'),
              ),
            ),
          ],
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
                      if (!context.mounted) return;
                      // Mất mạng (P1-10): xếp chi tiêu vào hàng đợi để tự
                      // gửi lại khi có mạng, thay vì bắt nhập lại từ đầu.
                      if (OfflineCache.isNetworkError(e)) {
                        final now = DateTime.now();
                        final op = OfflineQueueOp(
                          id: OfflineQueue.instance.newId(),
                          method: 'POST',
                          path: ApiConfig.personalExpenses,
                          body: {
                            'tripId': targetTripId,
                            'amount': amount,
                            'currency': 'VND',
                            'description': _descCtrl.text.trim(),
                            'category': _category,
                            'date':
                                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
                            'splitWith': const <String>[],
                          },
                          label:
                              'Thêm chi tiêu ${_descCtrl.text.trim()} (${amount}đ)',
                          createdAt: now,
                        );
                        await ref
                            .read(offlineProvider.notifier)
                            .enqueue(op);
                        if (context.mounted) {
                          showTopAppToast(
                            context,
                            'Mất mạng — đã lưu vào hàng đợi, sẽ gửi khi có mạng',
                          );
                          context.pop();
                        }
                      } else {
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
