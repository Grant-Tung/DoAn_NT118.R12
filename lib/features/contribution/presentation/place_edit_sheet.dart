import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/app_toast.dart';
import '../application/contribution_provider.dart';
import '../data/contribution_models.dart';

/// Bottom sheet "Đề xuất sửa" mở từ Chi tiết địa điểm (P1-7).
/// Chọn trường muốn sửa + nhập giá trị đề xuất → gửi duyệt.
Future<void> showPlaceEditSheet(
  BuildContext context,
  WidgetRef ref, {
  required String placeId,
  required String placeName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _PlaceEditSheet(
      placeId: placeId,
      placeName: placeName,
    ),
  );
}

class _PlaceEditSheet extends ConsumerStatefulWidget {
  const _PlaceEditSheet({required this.placeId, required this.placeName});

  final String placeId;
  final String placeName;

  @override
  ConsumerState<_PlaceEditSheet> createState() => _PlaceEditSheetState();
}

class _PlaceEditSheetState extends ConsumerState<_PlaceEditSheet> {
  String _field = PlaceEditFields.all.first;
  final _valueCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _valueCtrl.text.trim();
    if (value.isEmpty) {
      showTopAppToast(context, 'Nhập giá trị đề xuất trước đã');
      return;
    }
    setState(() => _submitting = true);
    final error = await ref
        .read(contributionProvider.notifier)
        .submitPlaceEdit(
          placeId: widget.placeId,
          field: _field,
          suggestedValue: value,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (error == null) {
      Navigator.pop(context);
      showTopAppToast(context, 'Đã gửi đề xuất sửa — chờ duyệt nhé');
    } else {
      showTopAppToast(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đề xuất sửa: ${widget.placeName}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'Thông tin bạn đề xuất sẽ được đội ngũ kiểm tra trước khi cập nhật.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _field,
            decoration: const InputDecoration(
              labelText: 'Trường muốn sửa',
              border: OutlineInputBorder(),
            ),
            items: PlaceEditFields.all
                .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _field = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _valueCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Giá trị đề xuất',
              hintText: 'VD: Giờ mở cửa 08:00 – 22:00',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Đang gửi…' : 'Gửi đề xuất'),
          ),
        ],
      ),
    );
  }
}
