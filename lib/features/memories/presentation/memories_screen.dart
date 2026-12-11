import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../application/memories_provider.dart';
import '../data/memory_models.dart';

/// Màn Kỷ niệm chuyến đi: lưới ảnh (mẫu sẵn trong app + ảnh mình thêm từ
/// thư viện hoặc bộ ảnh mẫu) và ghi chú checklist tick được.
///
/// Mở từ tab Kỷ niệm trong chi tiết chuyến đi. Mọi thay đổi lưu ngay vào
/// `tp_v1_memories` trên máy nên mở lại app vẫn còn.
class MemoriesScreen extends ConsumerStatefulWidget {
  const MemoriesScreen({super.key, this.tripId = '', this.tripTitle = ''});

  final String tripId;
  final String tripTitle;

  @override
  ConsumerState<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends ConsumerState<MemoriesScreen> {
  final _noteCtrl = TextEditingController();
  bool _addingPhotos = false;

  MemoriesNotifier get _notifier =>
      ref.read(memoriesProvider(widget.tripId).notifier);

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAddPhotoSheet() async {
    if (_addingPhotos) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppColors.sheetTopRadius),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              key: const ValueKey('memories_pick_gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              subtitle: const Text('Ảnh trong máy của bạn'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              key: const ValueKey('memories_pick_sample'),
              leading: const Icon(Icons.collections_outlined),
              title: const Text('Ảnh mẫu trong app'),
              subtitle: const Text('Ảnh du lịch có sẵn, không cần quyền ảnh'),
              onTap: () => Navigator.pop(ctx, 'sample'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'gallery') {
      await _pickFromGallery();
    } else if (choice == 'sample') {
      await _openSamplePhotos();
    }
  }

  Future<void> _pickFromGallery() async {
    List<XFile> files;
    try {
      files = await ImagePicker().pickMultiImage(imageQuality: 85);
    } catch (_) {
      if (!mounted) return;
      showTopAppToast(
        context,
        'Không mở được thư viện ảnh, bạn thử ảnh mẫu nhé',
      );
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() => _addingPhotos = true);
    final added = await _notifier.addGalleryPhotos(files);
    if (!mounted) return;
    setState(() => _addingPhotos = false);
    showTopAppToast(
      context,
      added > 0
          ? 'Đã thêm $added ảnh vào kỷ niệm'
          : 'Không thêm được ảnh, bạn thử lại nhé',
    );
  }

  Future<void> _openSamplePhotos() async {
    final selected = <String>{};
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppColors.sheetTopRadius),
        ),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ảnh mẫu trong app',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Chạm để chọn nhiều ảnh thêm vào kỷ niệm',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: kMemorySamplePhotos.length,
                  itemBuilder: (ctx, i) {
                    final path = kMemorySamplePhotos[i];
                    final isSelected = selected.contains(path);
                    return GestureDetector(
                      key: ValueKey('memories_sample_photo_$i'),
                      onTap: () => setSheetState(() {
                        if (isSelected) {
                          selected.remove(path);
                        } else {
                          selected.add(path);
                        }
                      }),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(
                            path: path,
                            borderRadius: AppColors.imageRadius,
                          ),
                          if (isSelected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryFilled,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('memories_sample_confirm'),
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, selected.toList()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  disabledBackgroundColor: AppColors.isDark(ctx)
                      ? AppColors.disabledBgDark
                      : AppColors.disabledBgLight,
                  disabledForegroundColor: AppColors.disabledText,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppColors.buttonRadius),
                  ),
                ),
                child: Text(
                  selected.isEmpty ? 'Chọn ảnh' : 'Thêm ${selected.length} ảnh',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final added = await _notifier.addSamplePhotos(picked);
    if (!mounted) return;
    showTopAppToast(context, 'Đã thêm $added ảnh vào kỷ niệm');
  }

  Future<void> _confirmDeletePhoto(MemoryPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBg(ctx),
        title: Text(
          'Xóa ảnh kỷ niệm?',
          style: TextStyle(color: AppColors.textPrimary(ctx)),
        ),
        content: Text(
          'Ảnh này sẽ bị xóa khỏi kỷ niệm chuyến đi.',
          style: TextStyle(color: AppColors.textSecondary(ctx)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('memories_delete_photo_confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _notifier.deletePhoto(photo.id);
    if (!mounted) return;
    showTopAppToast(context, 'Đã xóa ảnh kỷ niệm');
  }

  Future<void> _addNote() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty) return;
    _noteCtrl.clear();
    await _notifier.addNote(text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(memoriesProvider(widget.tripId));
    final bottomPadding =
        AppColors.shellBottomPadding + MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.screenBg(context),
        foregroundColor: AppColors.textPrimary(context),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Kỷ niệm chuyến đi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            if (widget.tripTitle.isNotEmpty)
              Text(
                widget.tripTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary(context),
                ),
              ),
          ],
        ),
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
              children: [
                _sectionHeader(
                  context,
                  icon: Icons.photo_library_outlined,
                  title: 'Ảnh kỷ niệm',
                  subtitle: '${state.photos.length} ảnh',
                  action: FilledButton.icon(
                    key: const ValueKey('memories_add_photo'),
                    onPressed: _addingPhotos ? null : _openAddPhotoSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppColors.buttonRadius,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: const Text(
                      'Thêm ảnh',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (state.photos.isEmpty)
                  _emptyBox(
                    context,
                    'Chưa có ảnh kỷ niệm nào. Thêm ảnh từ thư viện hoặc '
                    'ảnh mẫu trong app nhé.',
                  )
                else
                  GridView.builder(
                    key: const ValueKey('memories_photo_grid'),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: state.photos.length,
                    itemBuilder: (context, i) =>
                        _photoTile(context, state.photos, i),
                  ),
                const SizedBox(height: 24),
                _sectionHeader(
                  context,
                  icon: Icons.checklist_outlined,
                  title: 'Ghi chú chuyến đi',
                  subtitle: state.notes.isEmpty
                      ? 'Chưa có ghi chú'
                      : '${state.doneNoteCount}/${state.notes.length} đã xong',
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('memories_note_input'),
                        controller: _noteCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addNote(),
                        style: TextStyle(color: AppColors.textPrimary(context)),
                        decoration: InputDecoration(
                          hintText: 'Thêm ghi chú, vd: mua quà cho mẹ',
                          hintStyle: TextStyle(
                            color: AppColors.textSecondary(context),
                          ),
                          filled: true,
                          fillColor: AppColors.cardBg(context),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppColors.inputRadius,
                            ),
                            borderSide: BorderSide(
                              color: AppColors.border(context),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppColors.inputRadius,
                            ),
                            borderSide: BorderSide(
                              color: AppColors.border(context),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppColors.inputRadius,
                            ),
                            borderSide: const BorderSide(
                              color: AppColors.primaryFilled,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('memories_add_note'),
                      onPressed: _addNote,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryFilled,
                        minimumSize: const Size(72, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppColors.buttonRadius,
                          ),
                        ),
                      ),
                      child: const Text(
                        'Thêm',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (state.notes.isEmpty)
                  _emptyBox(
                    context,
                    'Chưa có ghi chú nào. Thêm việc cần làm sau chuyến '
                    'đi rồi tick khi xong nhé.',
                  )
                else
                  for (final note in state.notes) _noteTile(context, note),
              ],
            ),
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primarySoftBg(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppColors.primaryFilled),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
        ?action,
      ],
    );
  }

  Widget _emptyBox(BuildContext context, String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 13.5,
          color: AppColors.textSecondary(context),
        ),
      ),
    );
  }

  Widget _photoTile(BuildContext context, List<MemoryPhoto> photos, int index) {
    final photo = photos[index];
    return GestureDetector(
      key: ValueKey('memory_photo_${photo.id}'),
      onTap: () => openPhotoViewer(
        context,
        PhotoViewerArgs(
          images: [for (final p in photos) p.imagePath],
          initialIndex: index,
          title: widget.tripTitle.isEmpty
              ? 'Kỷ niệm chuyến đi'
              : widget.tripTitle,
          subtitle: photo.caption.isEmpty ? null : photo.caption,
          placeThumb: photo.imagePath,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppImage(path: photo.imagePath, borderRadius: AppColors.imageRadius),
          if (photo.caption.isNotEmpty) ...[
            const Positioned.fill(child: HeroGradient(height: 56)),
            Positioned(
              left: 8,
              right: 8,
              bottom: 7,
              child: Text(
                photo.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black45,
                      blurRadius: 6,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (photo.isMine) ...[
            Positioned(
              left: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryFilled,
                  borderRadius: BorderRadius.circular(AppColors.chipRadius),
                ),
                child: const Text(
                  'Của tôi',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: GestureDetector(
                key: ValueKey('memory_delete_photo_${photo.id}'),
                onTap: () => _confirmDeletePhoto(photo),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _noteTile(BuildContext context, MemoryNote note) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          Checkbox(
            key: ValueKey('memory_note_check_${note.id}'),
            value: note.done,
            activeColor: AppColors.primaryFilled,
            onChanged: (_) => _notifier.toggleNote(note),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _notifier.toggleNote(note),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  note.text,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: note.done
                        ? AppColors.textSecondary(context)
                        : AppColors.textPrimary(context),
                    decoration: note.done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: ValueKey('memory_note_delete_${note.id}'),
            tooltip: 'Xóa ghi chú',
            onPressed: () => _notifier.deleteNote(note.id),
            icon: Icon(
              Icons.delete_outline,
              size: 20,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
