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
  // Tiền tệ: chỉ VND dùng được; các tiền tệ khác ghi "Sắp có" — không bịa
  // tỷ giá, không convert giả (Hình 14.14).
  final String _currency = 'VND';
  // Tên những người cùng chia (không tính "Bạn"); rỗng = chỉ mình bạn.
  // Trước đây là Switch "Chia đều nhóm" với 2 tên cứng Kim/Linh.
  final _splitWith = <String>{};
  String? _selectedTripId;
  bool _scanning = false;
  String? _scanMessage;
  int _scanCount = 0;

  bool get _canSubmit =>
      (int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) > 0 &&
      _descCtrl.text.trim().isNotEmpty;

  /// Các trường còn thiếu, hiện ở dòng "Còn thiếu: ..." trên 2 nút đáy
  /// (Hình 14.14). Nhóm chi phí luôn có mặc định "Ăn uống" nên không liệt
  /// kê ở đây.
  List<String> get _missingFields {
    final missing = <String>[];
    if ((int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'\D'), '')) ?? 0) <=
        0) {
      missing.add('Số tiền');
    }
    if (_descCtrl.text.trim().isEmpty) missing.add('Mô tả');
    return missing;
  }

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

  /// Bottom sheet chọn tiền tệ (Hình 14.14: nút "₫ VND" ở cạnh ô số
  /// tiền). Chỉ VND khả dụng; các tiền tệ khác ghi "Sắp có" và bấm vào
  /// chỉ báo chưa hỗ trợ — không đổi tiền tệ, không convert số tiền.
  void _openCurrencySheet() {
    const currencies = [
      ('VND', '₫', 'Đồng Việt Nam'),
      ('USD', '\$', 'Đô la Mỹ'),
      ('EUR', '€', 'Euro'),
      ('JPY', '¥', 'Yên Nhật'),
      ('KRW', '₩', 'Won Hàn Quốc'),
      ('THB', '฿', 'Baht Thái'),
      ('SGD', '\$', 'Đô la Singapore'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Text(
                'Chọn tiền tệ',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...currencies.map((c) {
                final isActive = c.$1 == _currency;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: Text(
                      c.$2,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Text('${c.$1} · ${c.$3}'),
                  trailing: isActive
                      ? const Icon(
                          Icons.check_circle,
                          color: AppColors.greenPin,
                        )
                      : Text(
                          'Sắp có',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (!isActive) {
                      showTopAppToast(
                        context,
                        '${c.$1} sắp có — hiện chỉ hỗ trợ VND, số tiền không đổi.',
                      );
                    }
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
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
          // Ô số tiền + nút chọn tiền tệ (Hình 14.14).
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
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(LucideIcons.calendar),
            title: Text('Ngày chi'),
            subtitle: Text('Hôm nay'),
          ),
          // Chia với: chip "Bạn" + chip "+ Thêm người" (Hình 14.14),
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
                label: const Text('Thêm người'),
                onPressed: () => _openSplitPicker(memberNames),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _splitWith.isEmpty
                ? 'Chỉ mình bạn — thêm người để chia tiền như Splitwise'
                : 'Chia đều cho bạn và ${_splitWith.length} người',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textMuted,
            ),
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
          const SizedBox(height: 20),
          // Dòng "Còn thiếu: ..." + 2 nút CẠNH NHAU ở đáy (Hình 14.14).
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
                  onPressed: _scanning ? null : _openScanSheet,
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
                  onPressed: _canSubmit && targetTripId != null
                      ? () async {
                          final amount = int.parse(
                            _amountCtrl.text.replaceAll(RegExp(r'\D'), ''),
                          );
                          try {
                            await ref
                                .read(tripListProvider.notifier)
                                .addExpense(
                                  targetTripId,
                                  TripExpense(
                                    id:
                                        'e_${DateTime.now().millisecondsSinceEpoch}',
                                    title: _descCtrl.text.trim(),
                                    category: _category,
                                    amountVnd: amount,
                                    paidBy: me,
                                    dateLabel: 'Hôm nay',
                                    splitWith: [me, ..._splitWith],
                                  ),
                                );
                            if (!context.mounted) return;
                            showTopAppToast(context, 'Đã thêm chi tiêu');
                            context.pop();
                          } catch (e) {
                            if (!context.mounted) return;
                            // Mất mạng (P1-10): xếp chi tiêu vào hàng đợi
                            // để tự gửi lại khi có mạng, thay vì bắt nhập
                            // lại từ đầu.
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
                                  'splitWith': [me, ..._splitWith],
                                },
                                label:
                                    'Thêm chi tiêu ${_descCtrl.text.trim()} ($amountđ)',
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
                              showTopAppToast(
                                context,
                                'Lưu chi tiêu thất bại: $e',
                              );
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
