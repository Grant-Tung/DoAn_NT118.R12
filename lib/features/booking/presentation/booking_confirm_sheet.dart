import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../trip_detail/data/trip_models.dart' show formatVndExact;
import '../application/booking_provider.dart';
import '../data/booking_models.dart';
import 'booking_success_screen.dart';

/// Mở sheet xác nhận đặt chỗ/thanh toán cho [draft].
///
/// Bấm xác nhận: lưu đơn local, làm mới [bookingsProvider], gọi
/// [onCreated] (vd: xóa giỏ hàng, đánh dấu đã tham gia), đóng sheet rồi
/// mở [BookingSuccessScreen] kèm QR. Future trả về bản ghi đơn sau khi
/// màn thành công đóng; người dùng hủy sheet thì trả null.
Future<BookingRecord?> showBookingConfirmSheet(
  BuildContext context,
  BookingDraft draft, {
  FutureOr<void> Function(BookingRecord)? onCreated,
}) async {
  final record = await showModalBottomSheet<BookingRecord>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceBg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppColors.sheetTopRadius),
      ),
    ),
    builder: (_) => BookingConfirmSheet(draft: draft, onCreated: onCreated),
  );
  if (record == null || !context.mounted) return record;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BookingSuccessScreen(record: record),
    ),
  );
  return record;
}

/// Sheet xác nhận: ảnh, tiêu đề, thành phố/đối tác, chọn ngày, stepper
/// số lượng 1..20 (đơn hàng cố định 1, không nhân tiền), dòng chi tiết
/// nếu có, tổng tiền và nút xác nhận. Chống bấm đúp khi đang lưu; lỗi
/// thì toast và giữ sheet mở.
class BookingConfirmSheet extends ConsumerStatefulWidget {
  const BookingConfirmSheet({super.key, required this.draft, this.onCreated});

  final BookingDraft draft;
  final FutureOr<void> Function(BookingRecord)? onCreated;

  @override
  ConsumerState<BookingConfirmSheet> createState() =>
      _BookingConfirmSheetState();
}

class _BookingConfirmSheetState extends ConsumerState<BookingConfirmSheet> {
  late DateTime _date;
  int _quantity = 1;
  bool _submitting = false;

  BookingDraft get _draft => widget.draft;
  bool get _isOrder => _draft.kind == BookingKind.order;
  int get _totalVnd => _draft.totalForQuantity(_quantity);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date =
        _draft.defaultDate ??
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDay = DateTime(_date.year, _date.month, _date.day);
    // Ngày mặc định có thể ở quá khứ (sự kiện đã ấn định) hoặc xa hơn
    // một năm: nới biên picker để initialDate luôn nằm trong khoảng.
    final firstDate = selectedDay.isBefore(today) ? selectedDay : today;
    var lastDate = today.add(const Duration(days: 730));
    if (lastDate.isBefore(selectedDay)) {
      lastDate = selectedDay.add(const Duration(days: 30));
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDay,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  Future<void> _confirm() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final record = await ref
          .read(bookingRepositoryProvider)
          .createBooking(draft: _draft, date: _date, quantity: _quantity);
      ref.invalidate(bookingsProvider);
      try {
        await widget.onCreated?.call(record);
      } catch (_) {
        // Đơn đã lưu thành công: lỗi ở bước hậu xử lý (vd xóa giỏ) không
        // được chặn màn thành công hay khiến người dùng bấm lại tạo đơn
        // trùng. Chỉ báo nhẹ rồi vẫn đóng sheet như bình thường.
        if (mounted) {
          showTopAppToast(
            context,
            'Đã lưu đơn, nhưng bước xử lý kèm theo gặp lỗi',
          );
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(record);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showTopAppToast(context, 'Chưa lưu được đơn đặt. Thử lại nhé.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);
    final metaLine = [
      if (_draft.city.isNotEmpty) _draft.city,
      if (_draft.partnerName.isNotEmpty) _draft.partnerName,
    ].join(' • ');
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border(context),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoftBg(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _draft.kind.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryFilled,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close),
                  color: textSecondary,
                  tooltip: 'Đóng',
                ),
              ],
            ),
            if (_draft.image.isNotEmpty) ...[
              const SizedBox(height: 6),
              AppImage(
                path: _draft.image,
                width: double.infinity,
                height: 150,
                borderRadius: AppColors.cardRadius,
              ),
            ],
            const SizedBox(height: 12),
            Text(
              _draft.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            if (metaLine.isNotEmpty) ...[
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(Icons.place_outlined, size: 16, color: textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      metaLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            if (_draft.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _draft.note,
                style: TextStyle(fontSize: 13, color: textSecondary),
              ),
            ],
            const SizedBox(height: 18),
            _SheetRow(
              label: _draft.dateLabel,
              child: OutlinedButton.icon(
                key: const ValueKey('booking_date_button'),
                onPressed: _submitting ? null : _pickDate,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(formatBookingDate(_date)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: AppColors.border(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SheetRow(
              label: _draft.quantityLabel,
              child: _isOrder
                  ? Text(
                      '1 ${_draft.unitLabel}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StepperButton(
                          buttonKey: const ValueKey('booking_quantity_minus'),
                          icon: Icons.remove,
                          enabled: !_submitting && _quantity > 1,
                          onTap: () => setState(() => _quantity--),
                        ),
                        SizedBox(
                          width: 64,
                          child: Text(
                            '$_quantity ${_draft.unitLabel}',
                            key: const ValueKey('booking_quantity_value'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        _StepperButton(
                          buttonKey: const ValueKey('booking_quantity_plus'),
                          icon: Icons.add,
                          enabled: !_submitting && _quantity < 20,
                          onTap: () => setState(() => _quantity++),
                        ),
                      ],
                    ),
            ),
            if (_draft.lines.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Column(
                  children: [
                    for (final line in _draft.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            if (line.image.isNotEmpty) ...[
                              AppImage(
                                path: line.image,
                                width: 40,
                                height: 40,
                                borderRadius: 9,
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Text(
                                '${line.title} × ${line.quantity}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              formatVndExact(line.totalVnd),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Đơn giá',
                      style: TextStyle(fontSize: 13.5, color: textSecondary),
                    ),
                  ),
                  Text(
                    '${formatVndExact(_draft.unitPriceVnd)} / '
                    '${_draft.unitLabel}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Divider(color: AppColors.border(context), height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Tổng cộng',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    formatVndExact(_totalVnd),
                    key: const ValueKey('booking_total'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryFilled,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const ValueKey('booking_confirm_button'),
              onPressed: _submitting ? null : _confirm,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryFilled,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppColors.buttonRadius),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _isOrder ? 'Xác nhận thanh toán' : 'Xác nhận đặt',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
        const SizedBox(width: 12),
        child,
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.buttonKey,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: buttonKey,
      onPressed: enabled ? onTap : null,
      icon: Icon(icon, size: 19),
      color: AppColors.primaryFilled,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.primarySoftBg(context),
        disabledBackgroundColor: AppColors.border(context),
        minimumSize: const Size(38, 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
