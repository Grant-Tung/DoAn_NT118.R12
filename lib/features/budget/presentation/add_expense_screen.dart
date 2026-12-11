import 'dart:io';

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
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../data/receipt_scan_repository.dart';
import 'currency_converter_sheet.dart';

/// Màn Thêm chi phí:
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
  // Nhóm chi phí: chưa chọn gì lúc mở form (đúng — dòng
  // "Còn thiếu" liệt kê cả "Nhóm chi phí"); bắt buộc chọn mới lưu được.
  String? _category;
  // Tiền tệ chính của form là VND; nút ₫ VND mở sheet "Quy đổi nhanh"
  // (tỷ giá tham khảo) để quy đổi ngoại tệ sang VND rồi điền vào ô tiền.
  final String _currency = 'VND';
  // Tên những người cùng chia (không tính "Bạn"); rỗng = chỉ mình bạn.
  // Trước đây là Switch "Chia đều nhóm" với 2 tên cứng Kim/Linh.
  final _splitWith = <String>{};
  String? _selectedTripId;
  bool _scanning = false;
  String? _scanMessage;
  int _scanCount = 0;
  // Ảnh hóa đơn đã chọn (giữ lại để hiện thumbnail + xóa được).
  XFile? _receiptPhoto;
  // Ngày chi: mặc định hôm nay, bấm để đổi bằng date picker locale vi.
  DateTime _expenseDate = DateTime.now();
  bool _saving = false;
  String? _saveError;

  bool get _canSubmit =>
      (int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) > 0 &&
      _descCtrl.text.trim().isNotEmpty &&
      _category != null;

  /// Các trường còn thiếu, hiện ở dòng "Còn thiếu:..." trên 2 nút đáy
  List<String> get _missingFields {
    final missing = <String>[];
    if ((int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) <=
        0) {
      missing.add('Số tiền');
    }
    if (_descCtrl.text.trim().isEmpty) missing.add('Mô tả');
    if (_category == null) missing.add('Nhóm chi phí');
    return missing;
  }

  /// Nhãn ngày chi kiểu vi: "Th 7, 5 thg 12, 2026".
  String get _expenseDateLabel => _dateLabel(_expenseDate);

  String _dateLabel(DateTime d) {
    const weekdays = ['CN', 'Th 2', 'Th 3', 'Th 4', 'Th 5', 'Th 6', 'Th 7'];
    final wd = weekdays[d.weekday % 7];
    return '$wd, ${d.day} thg ${d.month}, ${d.year}';
  }

  bool get _expenseDateIsToday {
    final now = DateTime.now();
    return _expenseDate.year == now.year &&
        _expenseDate.month == now.month &&
        _expenseDate.day == now.day;
  }

  Future<void> _pickExpenseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('vi'),
    );
    if (picked != null && mounted) {
      setState(() => _expenseDate = picked);
    }
  }

  Future<void> _pickAndScan(
    ImageSource source,
    String? targetTripId,
    String me,
  ) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    // Giữ ảnh lại để hiện thumbnail + xóa được (không chỉ quét rồi bỏ).
    setState(() {
      _receiptPhoto = picked;
      _scanning = true;
      _scanMessage = null;
    });
    try {
      final scan = await ref
          .read(receiptScanRepositoryProvider)
          .scanReceipt(picked);
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanCount++;
        _scanMessage = 'Đã quét hóa đơn — kiểm tra thông tin rồi lưu nhé.';
      });
      await _openReceiptReview(scan, targetTripId, me);
    } catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      showTopAppToast(context, 'Quét hóa đơn thất bại: $e');
    }
  }

  /// Hóa đơn mẫu tại máy: xem thử luồng quét khi chưa có ảnh thật.
  Future<void> _useSampleReceipt(String? targetTripId, String me) async {
    setState(() {
      _scanning = true;
      _scanMessage = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    final scan = sampleReceiptScan(seed: _scanCount);
    setState(() {
      _scanning = false;
      _scanCount++;
      _scanMessage = 'Đã quét hóa đơn — kiểm tra thông tin rồi lưu nhé.';
    });
    await _openReceiptReview(scan, targetTripId, me);
  }

  /// Sheet kiểm tra kết quả quét: sửa tên quán, số tiền, nhóm chi phí
  /// và ngày chi trước khi lưu thành khoản chi thật vào chuyến đang
  /// chọn (cùng cơ chế addExpense của form). Chưa có chuyến thì điền
  /// các trường vào form để lưu sau.
  Future<void> _openReceiptReview(
    ReceiptScan scan,
    String? targetTripId,
    String me,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ReceiptReviewSheet(
        scan: scan,
        categories: _categories,
        initialDate: _expenseDate,
        saveLabel: targetTripId != null ? 'Lưu chi tiêu' : 'Điền vào form',
        dateLabel: _dateLabel,
        onSave: (amount, title, category, date) async {
          if (targetTripId != null) {
            await _saveExpense(
              targetTripId,
              me,
              amountOverride: amount,
              titleOverride: title,
              categoryOverride: category,
              dateOverride: date,
            );
          } else if (mounted) {
            setState(() {
              _amountCtrl.text = '$amount';
              _descCtrl.text = title;
              _category = category;
              _expenseDate = date;
            });
            showTopAppToast(context, 'Đã điền thông tin hóa đơn vào form');
          }
        },
      ),
    );
  }

  void _removeReceiptPhoto() {
    setState(() {
      _receiptPhoto = null;
      _scanMessage = null;
    });
  }

  void _openScanSheet(String? targetTripId, String me) {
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
                _pickAndScan(ImageSource.camera, targetTripId, me);
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.image),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndScan(ImageSource.gallery, targetTripId, me);
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.receipt),
              title: const Text('Dùng hóa đơn mẫu'),
              subtitle: const Text('Xem thử luồng quét khi chưa có ảnh'),
              onTap: () {
                Navigator.pop(ctx);
                _useSampleReceipt(targetTripId, me);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Sheet "Quy đổi nhanh" (nút "₫ VND" cạnh ô số tiền): quy đổi
  /// VND <-> USD/EUR/JPY/KRW... theo tỷ giá tham khảo, chọn dùng thì
  /// điền số VND vào ô số tiền. Form chính vẫn tính bằng VND.
  Future<void> _openCurrencySheet() async {
    final current =
        int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final vnd = await showCurrencyConverterSheet(
      context,
      initialVnd: current > 0 ? current : null,
    );
    if (vnd != null && mounted) {
      setState(() => _amountCtrl.text = '$vnd');
    }
  }

  /// Bộ chọn thành viên để chia tiền (thay Switch cũ): chip "Bạn" luôn
  /// có, bấm "+ Thêm người" mở sheet chọn từ thành viên chuyến đi hiện tại.
  Future<void> _openSplitPicker(List<String> memberNames) async {
    final selected = Set<String>.of(_splitWith);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text(
                'Chia với ai?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Chia đều cho những người đã chọn (kể cả bạn).',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
              const SizedBox(height: 8),
              if (memberNames.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Chuyến đi này chưa có thành viên khác — chỉ chia với bạn.',
                  ),
                )
              else
                ...memberNames.map(
                  (name) => CheckboxListTile(
                    value: selected.contains(name),
                    onChanged: (v) => setSheetState(() {
                      if (v == true) {
                        selected.add(name);
                      } else {
                        selected.remove(name);
                      }
                    }),
                    title: Text(name),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _splitWith
                          ..clear()
                          ..addAll(selected);
                      });
                      Navigator.pop(ctx);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    child: const Text('Xong'),
                  ),
                ),
              ),
            ],
          ),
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
                            ? '${s.description ?? 'Hóa đơn'} · '
                                  '${formatVndExact(s.amountMinor!)}'
                            : 'Ảnh hóa đơn đã lưu',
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

  /// Lưu khoản chi: chống bấm Lưu 2 lần (_saving), lỗi ngắn gọn kèm nút
  /// Thử lại ở banner inline (_saveError) thay vì chỉ toast.
  Future<void> _saveExpense(
    String targetTripId,
    String me, {
    int? amountOverride,
    String? titleOverride,
    String? categoryOverride,
    DateTime? dateOverride,
  }) async {
    if (_saving || (amountOverride == null && !_canSubmit)) return;
    final amount =
        amountOverride ??
        int.parse(_amountCtrl.text.replaceAll(RegExp(r'\D'), ''));
    final title = titleOverride ?? _descCtrl.text.trim();
    final category = categoryOverride ?? _category!;
    final expenseDate = dateOverride ?? _expenseDate;
    final isToday =
        expenseDate.year == DateTime.now().year &&
        expenseDate.month == DateTime.now().month &&
        expenseDate.day == DateTime.now().day;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(tripListProvider.notifier)
          .addExpense(
            targetTripId,
            TripExpense(
              id: 'e_${DateTime.now().millisecondsSinceEpoch}',
              title: title,
              category: category,
              amountVnd: amount,
              paidBy: me,
              dateLabel: isToday ? 'Hôm nay' : _dateLabel(expenseDate),
              splitWith: [me, ..._splitWith],
            ),
          );
      if (!mounted) return;
      setState(() => _saving = false);
      showTopAppToast(context, 'Đã thêm chi tiêu');
      context.pop();
    } catch (e) {
      if (!mounted) return;
      // Mất mạng: xếp chi tiêu vào hàng đợi để tự gửi lại khi
      // có mạng, thay vì bắt nhập lại từ đầu.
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
            'description': title,
            'category': category,
            'date':
                '${expenseDate.year}-${expenseDate.month.toString().padLeft(2, '0')}-${expenseDate.day.toString().padLeft(2, '0')}',
            'splitWith': [me, ..._splitWith],
          },
          label: 'Thêm chi tiêu $title ($amountđ)',
          createdAt: now,
        );
        await ref.read(offlineProvider.notifier).enqueue(op);
        if (mounted) {
          setState(() => _saving = false);
          showTopAppToast(
            context,
            'Mất mạng — đã lưu vào hàng đợi, sẽ gửi khi có mạng',
          );
          context.pop();
        }
      } else {
        setState(() {
          _saving = false;
          _saveError = 'Lưu chi tiêu thất bại. Kiểm tra mạng rồi thử lại.';
        });
      }
    }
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
    final me = ref.watch(authProvider).user?.displayName ?? 'Bạn';
    Trip? targetTrip;
    for (final t in trips) {
      if (t.id == targetTripId) targetTrip = t;
    }
    // Thành viên chuyến đi để chia tiền (trừ chính mình).
    final memberNames = (targetTrip?.members ?? const [])
        .map((m) => m.name)
        .where((n) => n.isNotEmpty && n != me)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Thêm chi phí')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!hasExplicitTrip) ...[
            if (trips.isEmpty) ...[
              AppEmptyState(
                icon: LucideIcons.route,
                title: 'Chưa có chuyến đi nào',
                subtitle: 'Hãy tạo chuyến đi trước để gắn khoản chi tiêu này.',
                actionLabel: 'Tạo chuyến đi ngay',
                onAction: () => context.pushReplacement('/trips/create'),
              ),
              const SizedBox(height: 14),
            ] else ...[
              DropdownButtonFormField<String>(
                key: ValueKey('trip_select_$targetTripId'),
                initialValue: targetTripId,
                // isExpanded để tên trip dài (vd "Đà Nẵng – Hội An 2026 ·
                // 13.11 → 15.11.2026") co lại với ellipsis thay vì tràn
                // phải 81px ở 360 (121px ở 320).
                isExpanded: true,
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
          // Ô số tiền + nút chọn tiền tệ.
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(
              color: AppColors.cardBg(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Số tiền *',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: _openCurrencySheet,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '₫ $_currency',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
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
          const Text('Ngày chi', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          // Ngày chi: bấm để đổi bằng date picker locale vi.
          InkWell(
            onTap: _pickExpenseDate,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border(context)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.calendar),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _expenseDateLabel,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_expenseDateIsToday)
                    Text(
                      'Hôm nay',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Chia với: chip "Bạn" + chip "+ Thêm người",
          // thay cho Switch cũ.
          const Text(
            'Chia với *',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const CircleAvatar(
                  radius: 11,
                  child: Icon(Icons.person, size: 14),
                ),
                label: const Text('Bạn'),
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
              ),
              for (final name in _splitWith)
                Chip(
                  label: Text(name),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  onDeleted: () => setState(() => _splitWith.remove(name)),
                ),
              ActionChip(
                avatar: const Icon(LucideIcons.user_plus, size: 16),
                label: const Text('+ Thêm người'),
                onPressed: () => _openSplitPicker(memberNames),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _splitWith.isEmpty
                ? 'Chỉ mình bạn — thêm người để chia tiền như Splitwise'
                : 'Chia đều cho bạn và ${_splitWith.length} người',
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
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
          // Hóa đơn: thumbnail ảnh đã chọn + nút xóa.
          if (_receiptPhoto != null) ...[
            const SizedBox(height: 8),
            const Text(
              'Hóa đơn',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_receiptPhoto!.path),
                    key: ValueKey('receipt_thumb_${_receiptPhoto!.path}'),
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      height: 120,
                      width: double.infinity,
                      color: AppColors.cardBg(context),
                      alignment: Alignment.center,
                      child: const Icon(LucideIcons.receipt, size: 32),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _removeReceiptPhoto,
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: Colors.white,
                          semanticLabel: 'Xóa ảnh hóa đơn',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          // Lỗi lưu: ngắn gọn + nút Thử lại.
          if (_saveError != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accentPink),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: AppColors.accentPink,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _saveError!,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                  TextButton(
                    onPressed: _saving || targetTripId == null
                        ? null
                        : () => _saveExpense(targetTripId, me),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // Dòng "Còn thiếu:..." + 2 nút CẠNH NHAU ở đáy.
          if (_missingFields.isNotEmpty) ...[
            Center(
              child: Text(
                'Còn thiếu: ${_missingFields.join(', ')}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scanning
                      ? null
                      : () => _openScanSheet(targetTripId, me),
                  icon: _scanning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.scan_line),
                  label: Text(_scanning ? 'Đang quét...' : 'Quét hóa đơn'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _canSubmit && targetTripId != null && !_saving
                      ? () => _saveExpense(targetTripId, me)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.greenPin,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: _saving
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Đang lưu...',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        )
                      : const Text(
                          'Thêm chi tiêu',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sheet kiểm tra hóa đơn — StatefulWidget tự giữ controller để
/// dispose đúng vòng đời route (tránh "used after being disposed"
/// khi animation đóng sheet còn chạy).
class _ReceiptReviewSheet extends StatefulWidget {
  const _ReceiptReviewSheet({
    required this.scan,
    required this.categories,
    required this.initialDate,
    required this.saveLabel,
    required this.dateLabel,
    required this.onSave,
  });

  final ReceiptScan scan;
  final List<String> categories;
  final DateTime initialDate;
  final String saveLabel;
  final String Function(DateTime) dateLabel;
  final Future<void> Function(
    int amount,
    String title,
    String category,
    DateTime date,
  )
  onSave;

  @override
  State<_ReceiptReviewSheet> createState() => _ReceiptReviewSheetState();
}

class _ReceiptReviewSheetState extends State<_ReceiptReviewSheet> {
  late final _descCtrl = TextEditingController(
    text: widget.scan.description ?? '',
  );
  late final _amountCtrl = TextEditingController(
    text: widget.scan.amountMinor != null ? '${widget.scan.amountMinor}' : '',
  );
  late String? _category = widget.categories.contains(widget.scan.category)
      ? widget.scan.category
      : null;
  late DateTime _date = widget.scan.expenseDate ?? widget.initialDate;

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _amount =>
      int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  bool get _canSave =>
      _amount > 0 && _descCtrl.text.trim().isNotEmpty && _category != null;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('vi'),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Kiểm tra hóa đơn',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Kết quả nhận diện mẫu — sửa lại nếu chưa đúng rồi lưu.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('receipt_desc_field'),
              controller: _descCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Tên quán / mô tả *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('receipt_amount_field'),
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Số tiền (VND) *',
                prefixText: '₫ ',
                border: OutlineInputBorder(),
              ),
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
              children: widget.categories.map((c) {
                return ChoiceChip(
                  label: Text(c),
                  selected: _category == c,
                  selectedColor: AppColors.primary.withValues(alpha: 0.16),
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.calendar),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ngày chi: ${widget.dateLabel(_date)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text('Hủy'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: !_canSave
                        ? null
                        : () async {
                            final amount = _amount;
                            final title = _descCtrl.text.trim();
                            final category = _category!;
                            final date = _date;
                            Navigator.pop(context);
                            await widget.onSave(
                              amount,
                              title,
                              category,
                              date,
                            );
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.greenPin,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      widget.saveLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
