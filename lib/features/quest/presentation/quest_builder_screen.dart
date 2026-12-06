import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../application/quest_builder_provider.dart';
import '../data/qr_code.dart';
import '../data/quest_builder_models.dart';

/// Trình dựng quest (P1-3): danh sách quest tôi đã dựng + tạo/sửa bản nháp
/// (tiêu đề, checkpoint: câu hỏi/đáp án/gợi ý/placeId) + phát hành.
/// Phát hành -> server đồng bộ thành quest công khai (theo backend).
/// AR chưa làm ở vòng này.
class QuestBuilderScreen extends ConsumerWidget {
  const QuestBuilderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(questBuilderProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tạo quest của tôi')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(context, ref, null),
        backgroundColor: AppColors.accentPink,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.drafts.isEmpty) {
            // Skeleton đúng hình card thay cho spinner trơ.
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, _) => const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      SkeletonBox(width: 40, height: 40, borderRadius: 20),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 150, height: 15),
                            SizedBox(height: 8),
                            SkeletonBox(width: 180, height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          if (state.error != null) {
            return Center(
              child: AppEmptyState(
                icon: Icons.error_outline,
                title: 'Không tải được quest đã dựng',
                subtitle: state.error!,
                actionLabel: 'Thử lại',
                onAction: () =>
                    ref.read(questBuilderProvider.notifier).load(),
              ),
            );
          }
          if (state.drafts.isEmpty) {
            return Center(
              child: AppEmptyState(
                icon: LucideIcons.trophy,
                title: 'Bạn chưa dựng quest nào',
                subtitle:
                    'Đặt tên, thêm checkpoint (câu hỏi + đáp án + gợi ý), rồi phát hành cho mọi người chơi.',
                actionLabel: 'Tạo quest',
                onAction: () => _openEditor(context, ref, null),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.drafts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final d = state.drafts[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: d.isPublished
                        ? AppColors.greenPin.withValues(alpha: 0.16)
                        : AppColors.primary.withValues(alpha: 0.14),
                    child: Icon(
                      d.isPublished
                          ? LucideIcons.globe
                          : LucideIcons.pencil,
                      color: d.isPublished
                          ? AppColors.greenPin
                          : AppColors.primary,
                    ),
                  ),
                  title: Text(
                    d.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${d.checkpoints.length} checkpoint · '
                    '${d.isPublished ? 'Đã phát hành' : 'Bản nháp'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!d.isPublished)
                        TextButton(
                          onPressed: () => ref
                              .read(questBuilderProvider.notifier)
                              .publish(d.id),
                          child: const Text('Phát hành'),
                        ),
                      IconButton(
                        icon: const Icon(LucideIcons.pencil, size: 18),
                        onPressed: () => _openEditor(context, ref, d),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _openEditor(BuildContext context, WidgetRef ref, QuestDraft? draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _QuestDraftEditor(draft: draft),
      ),
    );
  }
}

class _QuestDraftEditor extends ConsumerStatefulWidget {
  const _QuestDraftEditor({this.draft});

  final QuestDraft? draft;

  @override
  ConsumerState<_QuestDraftEditor> createState() => _QuestDraftEditorState();
}

class _QuestDraftEditorState extends ConsumerState<_QuestDraftEditor> {
  late final TextEditingController _titleCtrl;
  late List<QuestDraftCheckpoint> _cps;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.draft?.title ?? '');
    _cps = List.of(widget.draft?.checkpoints ?? const []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      showTopAppToast(context, 'Nhập tên quest trước đã');
      return;
    }
    if (_cps.isEmpty) {
      showTopAppToast(context, 'Thêm ít nhất 1 checkpoint');
      return;
    }
    final draft = QuestDraft(
      id: widget.draft?.id ?? '',
      title: title,
      status: widget.draft?.status ?? 'draft',
      checkpoints: _cps,
    );
    final saved = await ref.read(questBuilderProvider.notifier).save(draft);
    if (saved != null && mounted) {
      Navigator.of(context).pop();
      showTopAppToast(context, 'Đã lưu quest "${saved.title}"');
    }
  }

  void _addCheckpoint() {
    final qCtrl = TextEditingController();
    final aCtrl = TextEditingController();
    final hCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm checkpoint'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qCtrl,
                decoration: const InputDecoration(
                  labelText: 'Câu hỏi *',
                ),
              ),
              TextField(
                controller: aCtrl,
                decoration: const InputDecoration(
                  labelText: 'Đáp án đúng *',
                ),
              ),
              TextField(
                controller: hCtrl,
                decoration: const InputDecoration(
                  labelText: 'Gợi ý khi trả lời sai',
                ),
              ),
              TextField(
                controller: pCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mã địa điểm (placeId, nếu có)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (qCtrl.text.trim().isEmpty ||
                  aCtrl.text.trim().isEmpty) {
                // Báo rõ field nào thiếu thay vì đóng im lặng.
                showTopAppToast(
                  context,
                  'Nhập câu hỏi và đáp án trước đã',
                );
                return;
              }
              setState(() {
                _cps.add(
                  QuestDraftCheckpoint(
                    id: 'cp${_cps.length + 1}',
                    question: qCtrl.text.trim(),
                    answer: aCtrl.text.trim(),
                    hint: hCtrl.text.trim(),
                    placeId: pCtrl.text.trim(),
                  ),
                );
              });
              Navigator.pop(ctx);
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(questBuilderProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.draft == null ? 'Tạo quest mới' : 'Sửa quest'),
        actions: [
          if (state.isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Tên quest *'),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Checkpoint (${_cps.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _addCheckpoint,
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Thêm'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._cps.asMap().entries.map((e) {
            final cp = e.value;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(child: Text('${e.key + 1}')),
                title: Text(cp.question),
                subtitle: Text(
                  'Đáp án: ${cp.answer}'
                  '${cp.hint.isNotEmpty ? ' · Gợi ý: ${cp.hint}' : ''}'
                  '${cp.placeId.isNotEmpty ? ' · place: ${cp.placeId}' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.draft != null && widget.draft!.id.isNotEmpty)
                      IconButton(
                        tooltip: 'Mã QR checkpoint',
                        icon: const Icon(LucideIcons.qr_code, size: 18),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Mã QR checkpoint'),
                            content: Text(
                              buildQuestQr(
                                widget.draft!.id,
                                cp.id,
                                cp.answer,
                              ),
                              style: const TextStyle(fontSize: 13),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Đóng'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(LucideIcons.trash, size: 18),
                      onPressed: () =>
                          setState(() => _cps.removeAt(e.key)),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: state.isLoading ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
            child: const Text('Lưu bản nháp'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sau khi lưu, nhấn "Phát hành" ở danh sách để quest xuất hiện '
            'cho mọi người chơi. Mã QR checkpoint dùng để dán tại địa điểm thật.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
