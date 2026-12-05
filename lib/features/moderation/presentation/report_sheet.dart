import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/app_toast.dart';
import '../application/moderation_provider.dart';
import '../data/report_models.dart';

/// Mở bottom sheet báo cáo vi phạm cho 1 đối tượng.
/// [targetType]: 'post' | 'place' | 'comment' | 'user' | 'review'.
Future<void> showReportSheet(
  BuildContext context,
  WidgetRef ref, {
  required String targetType,
  required String targetId,
  String targetLabel = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => _ReportSheet(
      targetType: targetType,
      targetId: targetId,
      targetLabel: targetLabel,
    ),
  );
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({
    required this.targetType,
    required this.targetId,
    this.targetLabel = '',
  });

  final String targetType;
  final String targetId;
  final String targetLabel;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String _reason = ReportReason.all.first.key;
  final _detailCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _detailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Báo cáo vi phạm',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            widget.targetLabel.isEmpty
                ? 'Báo cáo nội dung này cho đội kiểm duyệt xem xét.'
                : 'Báo cáo: ${widget.targetLabel}',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          for (final reason in ReportReason.all)
            RadioListTile<String>(
              title: Text(reason.label),
              value: reason.key,
              groupValue: _reason,
              contentPadding: EdgeInsets.zero,
              onChanged: (v) =>
                  setState(() => _reason = v ?? ReportReason.all.first.key),
            ),
          TextField(
            controller: _detailCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Mô tả thêm (không bắt buộc)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      setState(() => _submitting = true);
                      final err = await ref
                          .read(moderationProvider.notifier)
                          .submitReport(
                            targetType: widget.targetType,
                            targetId: widget.targetId,
                            targetLabel: widget.targetLabel,
                            reason: _reason,
                            detail: _detailCtrl.text.trim(),
                          );
                      if (!mounted) return;
                      setState(() => _submitting = false);
                      if (err != null) {
                        showTopAppToast(context, err);
                        return;
                      }
                      Navigator.of(context).pop();
                      showTopAppToast(
                        context,
                        'Đã gửi báo cáo. Cảm ơn bạn!',
                      );
                    },
              child: const Text('Gửi báo cáo'),
            ),
          ),
        ],
      ),
    );
  }
}
