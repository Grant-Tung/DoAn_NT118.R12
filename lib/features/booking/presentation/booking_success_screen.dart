import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../trip_detail/data/trip_models.dart' show formatVndExact;
import '../data/booking_models.dart';
import 'my_bookings_screen.dart';

/// Màn thành công sau khi đặt chỗ/thanh toán, đồng thời là màn chi tiết
/// đơn khi mở lại từ "Đơn đặt của tôi" ([isNew] = false).
///
/// Hiện dấu tick, mã đơn, QR chứa mã + tiêu đề + ngày + tổng tiền để
/// quét kiểm tra tại quầy, cùng tóm tắt đơn. Nội dung cuộn được, không
/// tràn ở màn hẹp 320×700.
class BookingSuccessScreen extends StatelessWidget {
  const BookingSuccessScreen({
    super.key,
    required this.record,
    this.isNew = true,
  });

  final BookingRecord record;

  /// true: vừa đặt xong; false: xem lại chi tiết đơn đã đặt.
  final bool isNew;

  String get _heading {
    if (!isNew) return 'Chi tiết đơn đặt';
    return record.kind == BookingKind.order
        ? 'Thanh toán thành công'
        : 'Đặt chỗ thành công';
  }

  /// Nội dung nhúng trong QR: mã đơn + tiêu đề + ngày + tổng tiền.
  String get qrData => [
    'TravelPlanner',
    'Mã đơn: ${record.code}',
    record.title,
    'Ngày: ${formatBookingDate(record.date)}',
    'Tổng: ${formatVndExact(record.totalVnd)}',
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.screenBg(context),
        foregroundColor: textPrimary,
        elevation: 0,
        title: Text(
          record.kindLabel,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    size: 52,
                    color: AppColors.success,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _heading,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                record.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, color: textSecondary),
              ),
              if (record.image.isNotEmpty) ...[
                const SizedBox(height: 16),
                AppImage(
                  path: record.image,
                  width: double.infinity,
                  height: 150,
                  borderRadius: AppColors.cardRadius,
                ),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Column(
                  children: [
                    Text(
                      'Mã đơn',
                      style: TextStyle(fontSize: 12.5, color: textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      record.code,
                      key: const ValueKey('booking_code'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border(context)),
                      ),
                      child: QrImageView(
                        key: const ValueKey('booking_success_qr'),
                        data: qrData,
                        size: 196,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Colors.black,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Đưa mã này cho đối tác khi nhận dịch vụ',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Column(
                  children: [
                    _SummaryRow(label: 'Loại', value: record.kindLabel),
                    if (record.city.isNotEmpty)
                      _SummaryRow(label: 'Thành phố', value: record.city),
                    if (record.partnerName.isNotEmpty)
                      _SummaryRow(label: 'Đối tác', value: record.partnerName),
                    _SummaryRow(
                      label: 'Ngày',
                      value: formatBookingDate(record.date),
                    ),
                    _SummaryRow(label: 'Số lượng', value: '${record.quantity}'),
                    for (final line in record.lines)
                      _SummaryRow(
                        label: '${line.title} × ${line.quantity}',
                        value: formatVndExact(line.totalVnd),
                      ),
                    if (record.note.isNotEmpty)
                      _SummaryRow(label: 'Ghi chú', value: record.note),
                    _SummaryRow(label: 'Trạng thái', value: record.status),
                    _SummaryRow(
                      label: 'Tổng cộng',
                      value: formatVndExact(record.totalVnd),
                      emphasized: true,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MyBookingsScreen(),
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppColors.buttonRadius),
                  ),
                ),
                child: const Text(
                  'Đơn đặt của tôi',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  minimumSize: const Size.fromHeight(52),
                  side: BorderSide(color: AppColors.border(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppColors.buttonRadius),
                  ),
                ),
                child: const Text(
                  'Hoàn tất',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool emphasized;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: AppColors.border(context)))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(
                fontSize: emphasized ? 15 : 13.5,
                fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
                color: emphasized
                    ? AppColors.textPrimary(context)
                    : AppColors.textSecondary(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: emphasized ? 16 : 13.5,
                fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
                color: emphasized
                    ? AppColors.primaryFilled
                    : AppColors.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
