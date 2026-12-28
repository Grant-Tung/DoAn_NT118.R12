import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/storage/local_demo_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../explore/data/mock_catalog.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../application/feed_provider.dart';
import '../data/feed_models.dart';

/// Mở màn soạn bài kiểu Threads (khung ảnh 4:5) dạng sheet gần toàn màn.
///
/// Trả về `true` khi đã đăng bài. Đi từ nút "Viết bài" ở Profile; menu
/// `+` không có mục đăng bài nên không gắn thêm lối vào ở đó.
Future<bool> showPostComposerSheet(
  BuildContext context, {
  required String authorName,
  required String authorHandle,
  required String avatarPath,
}) async {
  final posted = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.cardBg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => PostComposerSheet(
      authorName: authorName,
      authorHandle: authorHandle,
      avatarPath: avatarPath,
    ),
  );
  return posted ?? false;
}

/// Một ảnh đã chọn trong màn soạn bài: hoặc ảnh mẫu sẵn trong app
/// (asset), hoặc ảnh từ thư viện máy (chưa copy, chỉ copy khi đăng).
class _PickedImage {
  const _PickedImage.asset(this.assetPath) : file = null;
  const _PickedImage.gallery(this.file) : assetPath = null;

  final String? assetPath;
  final XFile? file;

  String get key => assetPath ?? file!.path;
}

class PostComposerSheet extends ConsumerStatefulWidget {
  const PostComposerSheet({
    super.key,
    required this.authorName,
    required this.authorHandle,
    required this.avatarPath,
  });

  final String authorName;
  final String authorHandle;
  final String avatarPath;

  @override
  ConsumerState<PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends ConsumerState<PostComposerSheet> {
  static const _feelings = [
    '😊 Vui vẻ',
    '🌿 Chill',
    '🤩 Hào hứng',
    '🙏 Biết ơn',
    '🏠 Nhớ nhà',
    '🍜 No căng',
    '📸 Săn ảnh đẹp',
    '☁️ Săn mây',
  ];

  final _captionCtrl = TextEditingController();
  final List<_PickedImage> _images = [];
  String _placeName = '';
  String _placeAddress = '';
  String _placeCategory = '';
  String? _tripId;
  String _tripTitle = '';
  String _feeling = '';
  bool _publishing = false;

  bool get _canPublish =>
      !_publishing &&
      (_captionCtrl.text.trim().isNotEmpty || _images.isNotEmpty);

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  void _addImages(Iterable<_PickedImage> picked) {
    setState(() {
      for (final image in picked) {
        if (_images.length >= 10) break;
        if (_images.any((e) => e.key == image.key)) continue;
        _images.add(image);
      }
    });
  }

  Future<void> _pickFromGallery() async {
    try {
      final files = await ImagePicker().pickMultiImage(imageQuality: 85);
      if (files.isEmpty || !mounted) return;
      _addImages(files.map(_PickedImage.gallery));
    } catch (_) {
      if (!mounted) return;
      showTopAppToast(
        context,
        'Không mở được thư viện ảnh, bạn thử ảnh mẫu nhé',
      );
    }
  }

  /// Chọn ảnh: thư viện máy hoặc bộ ảnh mẫu sẵn trong app (demo không
  /// cần cấp quyền ảnh vẫn đăng được bài có ảnh).
  Future<void> _openImagePicker() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              key: const ValueKey('composer_pick_gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn từ thư viện'),
              subtitle: const Text('Chọn nhiều ảnh trong máy'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              key: const ValueKey('composer_pick_sample'),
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

  Future<void> _openSamplePhotos() async {
    final selected = <String>{};
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                'Chạm để chọn nhiều ảnh, khung hiển thị 4:5',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 4 / 5,
                      ),
                  itemCount: kRotatingRealPhotos.length,
                  itemBuilder: (ctx, i) {
                    final path = kRotatingRealPhotos[i];
                    final isSelected = selected.contains(path);
                    return GestureDetector(
                      key: ValueKey('sample_photo_$i'),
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
                          AppImage(path: path, borderRadius: 12),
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
                key: const ValueKey('sample_photo_confirm'),
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, selected.toList()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  selected.isEmpty
                      ? 'Chọn ảnh'
                      : 'Thêm ${selected.length} ảnh',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    _addImages(picked.map(_PickedImage.asset));
  }

  Future<void> _openPlacePicker() async {
    final places = MockCatalog.places.take(15).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gắn địa điểm',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: places.length,
                itemBuilder: (ctx, i) {
                  final place = places[i];
                  final name = place.originalName ?? place.name;
                  return ListTile(
                    key: ValueKey('composer_place_$i'),
                    contentPadding: EdgeInsets.zero,
                    leading: AppImage(
                      path: place.image,
                      width: 48,
                      height: 48,
                      borderRadius: 10,
                    ),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${place.city} · ${place.category}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: _placeName == name
                        ? const Icon(
                            Icons.check_circle,
                            color: AppColors.primaryFilled,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _placeName = name;
                        _placeAddress = place.address;
                        _placeCategory = place.category;
                      });
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openTripPicker() async {
    final trips = ref.read(tripListProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gắn chuyến đi',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 8),
            if (trips.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Chưa có chuyến đi nào. Tạo lịch trình bằng nút + rồi quay lại gắn vào bài nhé.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary(ctx),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: trips.length,
                  itemBuilder: (ctx, i) {
                    final trip = trips[i];
                    return ListTile(
                      key: ValueKey('composer_trip_$i'),
                      contentPadding: EdgeInsets.zero,
                      leading: AppImage(
                        path: trip.coverImage.isEmpty
                            ? AppImages.fallbackPhoto
                            : trip.coverImage,
                        width: 48,
                        height: 48,
                        borderRadius: 10,
                      ),
                      title: Text(
                        trip.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${trip.dateRangeLabel} · ${trip.dayCount} ngày',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: _tripId == trip.id
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primaryFilled,
                            )
                          : null,
                      onTap: () {
                        setState(() {
                          _tripId = trip.id;
                          _tripTitle = trip.title;
                        });
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFeelingPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bạn đang cảm thấy thế nào?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(ctx),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final feeling in _feelings)
                  ChoiceChip(
                    label: Text(feeling),
                    selected: _feeling == feeling,
                    onSelected: (_) {
                      setState(() => _feeling = feeling);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _publish() async {
    if (!_canPublish) return;
    setState(() => _publishing = true);
    final store = LocalDemoStore();
    final imagePaths = <String>[];
    for (final image in _images) {
      if (image.assetPath != null) {
        imagePaths.add(image.assetPath!);
      } else {
        // Ảnh thư viện: copy vào user_media/, JSON chỉ lưu path tương đối.
        try {
          imagePaths.add(await store.saveLocalMedia(image.file!));
        } catch (_) {
          // Copy lỗi 1 ảnh thì bỏ ảnh đó, bài vẫn đăng được.
        }
      }
    }
    const feedCategories = [
      'Chuyến đi',
      'Nhà hàng',
      'Đồ uống',
      'Tham quan',
      'Lưu trú',
    ];
    final category = feedCategories.contains(_placeCategory)
        ? _placeCategory
        : (_placeName.isNotEmpty ? 'Tham quan' : 'Chuyến đi');
    await ref
        .read(feedProvider.notifier)
        .publishLocalPost(
          authorName: widget.authorName,
          authorHandle: widget.authorHandle,
          authorAvatar: widget.avatarPath,
          caption: _captionCtrl.text,
          images: imagePaths,
          placeName: _placeName,
          address: _placeAddress,
          category: category,
          feeling: _feeling,
          tripId: _tripId,
          attachedTripTitle: _tripTitle,
          visibility: 'friends',
        );
    HapticFeedback.lightImpact();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.92,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Bài viết mới',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.group_outlined,
                              size: 13,
                              color: AppColors.textSecondary(context),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Chỉ bạn bè xem được',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    key: const ValueKey('composer_publish'),
                    onPressed: _canPublish ? _publish : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      disabledBackgroundColor: AppColors.isDark(context)
                          ? AppColors.disabledBgDark
                          : AppColors.disabledBgLight,
                      disabledForegroundColor: AppColors.disabledText,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      _publishing ? 'Đang đăng...' : 'Đăng',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.border(context)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppAvatar(
                        name: widget.authorName,
                        imagePath: widget.avatarPath,
                        radius: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.authorName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              widget.authorHandle,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                            TextField(
                              key: const ValueKey('composer_caption'),
                              controller: _captionCtrl,
                              minLines: 3,
                              maxLines: 8,
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.4,
                                color: AppColors.textPrimary(context),
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Chia sẻ khoảnh khắc chuyến đi của bạn...',
                                hintStyle: TextStyle(
                                  fontSize: 16,
                                  color: AppColors.textSecondary(context),
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.only(top: 6),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 200,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        // Ít ảnh: dựng sẵn để vuốt mượt và nút xóa luôn sẵn sàng.
                        cacheExtent: 600,
                        itemCount: _images.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, i) {
                          final image = _images[i];
                          return SizedBox(
                            key: ValueKey('composer_image_$i'),
                            width: 160,
                            child: AspectRatio(
                              aspectRatio: 4 / 5,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: image.assetPath != null
                                        ? AppImage(
                                            path: image.assetPath!,
                                            fit: BoxFit.cover,
                                          )
                                        : Image.file(
                                            File(image.file!.path),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const AppImage(
                                                  path:
                                                      AppImages.fallbackPhoto,
                                                  fit: BoxFit.cover,
                                                ),
                                          ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: GestureDetector(
                                      key: ValueKey(
                                        'composer_remove_image_$i',
                                      ),
                                      onTap: () =>
                                          setState(() => _images.removeAt(i)),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.55,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          size: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (_placeName.isNotEmpty ||
                      _tripTitle.isNotEmpty ||
                      _feeling.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_placeName.isNotEmpty)
                          _AttachmentChip(
                            icon: Icons.location_on_outlined,
                            label: _placeName,
                            onRemove: () => setState(() {
                              _placeName = '';
                              _placeAddress = '';
                              _placeCategory = '';
                            }),
                          ),
                        if (_tripTitle.isNotEmpty)
                          _AttachmentChip(
                            icon: Icons.route_outlined,
                            label: _tripTitle,
                            onRemove: () => setState(() {
                              _tripId = null;
                              _tripTitle = '';
                            }),
                          ),
                        if (_feeling.isNotEmpty)
                          _AttachmentChip(
                            icon: Icons.emoji_emotions_outlined,
                            label: _feeling,
                            onRemove: () => setState(() => _feeling = ''),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.border(context)),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    _ToolButton(
                      buttonKey: const ValueKey('composer_tool_photo'),
                      icon: Icons.image_outlined,
                      label: 'Ảnh',
                      active: _images.isNotEmpty,
                      onTap: _openImagePicker,
                    ),
                    _ToolButton(
                      buttonKey: const ValueKey('composer_tool_place'),
                      icon: Icons.location_on_outlined,
                      label: 'Địa điểm',
                      active: _placeName.isNotEmpty,
                      onTap: _openPlacePicker,
                    ),
                    _ToolButton(
                      buttonKey: const ValueKey('composer_tool_trip'),
                      icon: Icons.route_outlined,
                      label: 'Chuyến đi',
                      active: _tripTitle.isNotEmpty,
                      onTap: _openTripPicker,
                    ),
                    _ToolButton(
                      buttonKey: const ValueKey('composer_tool_feeling'),
                      icon: Icons.emoji_emotions_outlined,
                      label: 'Cảm xúc',
                      active: _feeling.isNotEmpty,
                      onTap: _openFeelingPicker,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active
        ? AppColors.primaryFilled
        : AppColors.textSecondary(context);
    return Expanded(
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.icon,
    required this.label,
    required this.onRemove,
  });

  final IconData icon;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.isDark(context)
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.primaryFilled),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
          const SizedBox(width: 2),
          GestureDetector(
            onTap: onRemove,
            child: Icon(
              Icons.close,
              size: 15,
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}
