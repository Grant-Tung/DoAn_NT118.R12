import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../data/location_images_repository.dart';

/// State ảnh của 1 địa điểm (`/v1/api/location-images`).
///
/// WIRING (chưa áp dụng — file màn hình thuộc agent khác):
/// `lib/features/explore/presentation/place_detail_screen.dart` đang dùng
/// `place.gallery` cục bộ (dòng ~267: `place.gallery.isNotEmpty ? ...`).
/// Để dùng ảnh server thay gallery cục bộ, trong `PlaceDetailScreen`
/// (sau khi agent kia xong) thêm:
///   `final images = ref.watch(locationImagesProvider(place.id));`
/// rồi thay `gallery` bằng `images.images.map((i) => i.url)` — URL dạng
/// `/uploads/places/...` cần nối API base URL trước khi đưa vào
/// `AppImage` (xem `resolveServerImageUrl` trong explore_repository nếu
/// có, hoặc nối `EnvConfig.apiBaseUrl + url`).
class LocationImagesState {
  const LocationImagesState({
    this.images = const [],
    this.isLoading = false,
    this.error,
  });

  final List<LocationImage> images;
  final bool isLoading;
  final String? error;

  LocationImagesState copyWith({
    List<LocationImage>? images,
    bool? isLoading,
    String? error,
  }) => LocationImagesState(
    images: images ?? this.images,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class LocationImagesNotifier extends Notifier<LocationImagesState> {
  LocationImagesNotifier(this._placeId);

  final String _placeId;

  @override
  LocationImagesState build() {
    Future.microtask(() => load(_placeId));
    return const LocationImagesState(isLoading: true);
  }

  Future<void> load(String placeId) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final images = await ref
          .read(locationImagesRepositoryProvider)
          .listLocationImages(placeId: placeId);
      state = state.copyWith(images: images, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được ảnh địa điểm: $e',
      );
    }
  }

  /// Upload ảnh mới cho địa điểm rồi thêm vào đầu danh sách.
  Future<LocationImage?> upload(String placeId, XFile file) async {
    try {
      final image = await ref
          .read(locationImagesRepositoryProvider)
          .uploadLocationImage(placeId: placeId, file: file);
      state = state.copyWith(images: [image, ...state.images]);
      return image;
    } catch (e) {
      state = state.copyWith(error: 'Không tải ảnh lên được: $e');
      return null;
    }
  }
}

final locationImagesProvider =
    NotifierProvider.family<
      LocationImagesNotifier,
      LocationImagesState,
      String
    >((placeId) => LocationImagesNotifier(placeId));
