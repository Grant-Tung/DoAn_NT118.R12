import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/files/file_upload_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../explore/data/explore_models.dart';
import '../application/admin_places_provider.dart';
import '../data/admin_places_repository.dart';

/// Màn sửa 1 địa điểm (admin demo): chỉ sửa mô tả + ảnh.
/// Tên, địa chỉ, thành phố... chỉ đọc, không sửa được ở đây.
class AdminPlaceEditScreen extends ConsumerStatefulWidget {
  const AdminPlaceEditScreen({super.key, required this.place});

  final PlaceSummary place;

  @override
  ConsumerState<AdminPlaceEditScreen> createState() =>
      _AdminPlaceEditScreenState();
}

class _AdminPlaceEditScreenState
    extends ConsumerState<AdminPlaceEditScreen> {
  late final TextEditingController _descriptionController;
  late List<String> _images;
  bool _uploading = false;
  int _descriptionLength = 0;

  /// Ảnh ban đầu: gallery server trả (hoặc asset fallback thì coi như
  /// chưa có ảnh có sẵn — không PATCH đường dẫn asset lên server).
  static List<String> _initialImages(PlaceSummary place) {
    if (place.gallery.isNotEmpty) return List.of(place.gallery);
    final image = place.image;
    if (image.startsWith('http') || image.startsWith('/uploads/')) {
      return [image];
    }
    return [];
  }

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(
      text: widget.place.description,
    );
    _descriptionLength = _descriptionController.text.length;
    _descriptionController.addListener(() {
      final len = _descriptionController.text.length;
      if (len != _descriptionLength) {
        setState(() => _descriptionLength = len);
      }
    });
    _images = _initialImages(widget.place);
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final remaining = adminPlaceMaxImages - _images.length;
    if (remaining <= 0) {
      showTopAppToast(context, 'Tối đa $adminPlaceMaxImages ảnh');
      return;
    }
    final picked = await ImagePicker().pickMultiImage(limit: remaining);
    if (picked.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    try {
      final uploaded = await ref
          .read(fileUploadRepositoryProvider)
          .uploadMultiple(picked);
      if (!mounted) return;
      setState(
        () => _images = [..._images, ...uploaded.map((f) => f.url)],
      );
    } catch (e) {
      if (mounted) showTopAppToast(context, 'Không tải ảnh lên được: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_descriptionController.text.length >
        adminPlaceMaxDescriptionLength) {
      showTopAppToast(
        context,
        'Mô tả tối đa $adminPlaceMaxDescriptionLength ký tự.',
      );
      return;
    }
    if (_images.length > adminPlaceMaxImages) {
      showTopAppToast(context, 'Tối đa $adminPlaceMaxImages ảnh');
      return;
    }
    final updated = await ref
        .read(adminPlacesProvider.notifier)
        .updatePlace(
          placeId: widget.place.id,
          description: _descriptionController.text,
          images: _images,
        );
    if (!mounted) return;
    if (updated != null) {
      showTopAppToast(context, 'Đã lưu');
      context.pop(true);
    } else {
      // Lỗi ngắn gọn đã nằm trong state.error và hiện ngay dưới nút Lưu
      // (nút vẫn bấm được để thử lại) — toast chỉ nhắc ngắn.
      showTopAppToast(
        context,
        ref.read(adminPlacesProvider).error ?? 'Không lưu được',
      );
    }
  }

  /// Ảnh trong lưới: http(s)/asset qua AppImage; `/uploads/...` nối base
  /// URL; đường dẫn file local (mock upload) dùng Image.file.
  Widget _imageTile(String path) {
    final resolved = resolvePlaceImageUrl(path);
    if (resolved.startsWith('http://') ||
        resolved.startsWith('https://') ||
        resolved.startsWith('assets/')) {
      return AppImage(path: resolved, width: 110, height: 110);
    }
    if (resolved.startsWith('/uploads/')) {
      // Mock mode: không có base URL nên /uploads/... không tải được
      // hiện ảnh fallback thay vì ô lỗi (server thật vẫn lưu đúng URL).
      return AppImage(
        path: AppImages.fallbackPhoto,
        width: 110,
        height: 110,
      );
    }
    return Image.file(
      File(path),
      width: 110,
      height: 110,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => AppImage(
        path: AppImages.fallbackPhoto,
        width: 110,
        height: 110,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminState = ref.watch(adminPlacesProvider);
    final isSaving = adminState.isSaving;
    final saveError = adminState.error;
    final place = widget.place;
    return Scaffold(
      backgroundColor: AppColors.settingsScreenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.settingsScreenBg(context),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary(context)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          place.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${place.city} • ${place.category}',
              style: TextStyle(color: AppColors.textSecondary(context)),
            ),
            if (place.address.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                place.address,
                style: TextStyle(color: AppColors.textSecondary(context)),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Mô tả',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionController,
              maxLines: 6,
              maxLength: adminPlaceMaxDescriptionLength,
              decoration: InputDecoration(
                hintText: 'Mô tả địa điểm...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: AppColors.cardBg(context),
                // Ẩn bộ đếm mặc định — dòng đếm riêng bên dưới rõ hơn.
                counterText: '',
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '$_descriptionLength/$adminPlaceMaxDescriptionLength ký tự',
                style: TextStyle(
                  fontSize: 12,
                  color: _descriptionLength >
                          adminPlaceMaxDescriptionLength
                      ? AppColors.dangerRed
                      : AppColors.textSecondary(context),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Ảnh (${_images.length}/$adminPlaceMaxImages)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const Spacer(),
                if (_uploading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _images.length + 1,
              itemBuilder: (context, index) {
                if (index == _images.length) {
                  return InkWell(
                    onTap: _uploading ? null : _pickImages,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border(context)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.add_photo_alternate_outlined),
                    ),
                  );
                }
                final path = _images[index];
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _imageTile(path),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _images.removeAt(index)),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: AppColors.dangerRed,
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
                );
              },
            ),
            const SizedBox(height: 24),
            // Lỗi lưu (vd: 403 không phải admin, 422 vượt giới hạn) hiện
            // câu ngắn gọn tại đây; nút Lưu vẫn bấm được để thử lại.
            if (saveError != null) ...[
              Text(
                saveError,
                style: const TextStyle(color: AppColors.dangerRed),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isSaving || _uploading ? null : _save,
                child: Text(isSaving ? 'Đang lưu...' : 'Lưu thay đổi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
