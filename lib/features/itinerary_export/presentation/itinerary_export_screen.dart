import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../data/itinerary_pdf.dart';

/// Xuất lịch trình chuyến đi (P1-16).
/// PDF client-side (package `pdf`, font BeVietnamPro). File lưu vào thư
/// mục tạm rồi chia sẻ qua `share_plus`.
/// DOCX chưa hỗ trợ — không có package Dart miễn phí đáng tin để tạo .docx
/// đầy đủ định dạng (ghi rõ trong màn hình + MEMORY.md).
class ItineraryExportScreen extends ConsumerStatefulWidget {
  const ItineraryExportScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ItineraryExportScreen> createState() =>
      _ItineraryExportScreenState();
}

class _ItineraryExportScreenState
    extends ConsumerState<ItineraryExportScreen> {
  bool _isExporting = false;
  String? _lastFilePath;

  Trip? _findTrip(List<Trip> trips) {
    for (final t in trips) {
      if (t.id == widget.tripId) return t;
    }
    // Hướng 3: id lạ KHÔNG được fallback sang trip đầu tiên (cùng lỗi đã
    // sửa ở TripDetailScreen, BAO-CAO-TEST-2 §6) — xuất nhầm PDF của
    // trip khác còn tệ hơn báo không tìm thấy.
    return null;
  }

  Future<void> _exportPdf() async {
    final trip = _findTrip(ref.read(tripListProvider));
    if (trip == null) return;
    setState(() => _isExporting = true);
    try {
      final bytes = await buildItineraryPdf(trip);
      final dir = await getTemporaryDirectory();
      final safeTitle = trip.title
          .replaceAll(RegExp(r'[^\wÀ-ỹ ]'), '')
          .trim()
          .replaceAll(' ', '_');
      final file = File(
        '${dir.path}/lich-trinh-${safeTitle.isEmpty ? widget.tripId : safeTitle}.pdf',
      );
      await file.writeAsBytes(bytes);
      setState(() => _lastFilePath = file.path);
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'Lịch trình ${trip.title}',
      );
    } catch (e) {
      if (!mounted) return;
      showTopAppToast(context, 'Xuất PDF thất bại: $e');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = _findTrip(ref.watch(tripListProvider));
    // Hướng 3: đang tải trip thì spinner, không báo "không tìm thấy" giả.
    final tripsLoading = ref.watch(tripListLoadingProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Xuất lịch trình')),
      body: tripsLoading && trip == null
          ? const Center(child: CircularProgressIndicator())
          : trip == null
              ? const Center(child: Text('Không tìm thấy chuyến đi.'))
              : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  trip.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  trip.dateRangeLabel,
                  style: TextStyle(color: AppColors.textSecondary(context)),
                ),
                const SizedBox(height: 20),
                _SummaryRow(label: 'Số ngày', value: '${trip.dayCount}'),
                _SummaryRow(
                  label: 'Hoạt động',
                  value: '${trip.activities.length}',
                ),
                _SummaryRow(
                  label: 'Khoản chi',
                  value: '${trip.expenses.length}',
                ),
                _SummaryRow(label: 'Ghi chú', value: '${trip.notes.length}'),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isExporting ? null : _exportPdf,
                    icon: _isExporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(
                      _isExporting ? 'Đang xuất…' : 'Xuất file PDF',
                    ),
                  ),
                ),
                if (_lastFilePath != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'File đã lưu tạm tại: $_lastFilePath',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Định dạng DOCX chưa được hỗ trợ — hiện chỉ xuất PDF. '
                    'File PDF gồm lịch trình theo ngày, chi tiêu theo danh '
                    'mục và ghi chú của chuyến đi.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
