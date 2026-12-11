import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_demo_store.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../profile/application/profile_provider.dart';
import '../../saved_items/application/saved_items_provider.dart';
import '../data/explore_models.dart';

/// Lưu quán ăn vào kho demo trên máy (`tp_v1_saved`) để tắt/mở lại app
/// vẫn còn, đồng thời màn Đã lưu/Bộ sưu tập đọc được qua
/// `MockSavedItemsRepository.recent()` (repo gộp entry từ cùng key này).
///
/// Entry JSON: `{id: foodId, kind: 'food', name, city, image}`.

/// Id các quán đã lưu trong `tp_v1_saved`.
Future<Set<String>> readSavedFoodIds() async {
  final entries = await LocalDemoStore().readList(LocalDemoStore.savedKey);
  return {
    for (final e in entries)
      if (e['id'] is String && (e['id'] as String).isNotEmpty)
        e['id'] as String,
  };
}

/// Bật/tắt lưu [food]. Trả về `true` nếu sau thao tác quán đang được lưu.
/// Sau khi ghi, invalidate provider của màn Đã lưu để UI khác cập nhật.
Future<bool> toggleSavedFood(WidgetRef ref, FoodItem food) async {
  final store = LocalDemoStore();
  final savedIds = await readSavedFoodIds();
  final bool nowSaved;
  if (savedIds.contains(food.id)) {
    await store.removeById(LocalDemoStore.savedKey, food.id);
    nowSaved = false;
  } else {
    await store.upsert(LocalDemoStore.savedKey, {
      'id': food.id,
      'kind': 'food',
      'name': food.name,
      'city': food.city,
      'image': food.image,
    });
    nowSaved = true;
  }
  ref.invalidate(savedItemsProvider);
  ref.invalidate(savedPlacesProvider);
  return nowSaved;
}

/// Định dạng tiền VND: `50000` -> `50.000đ`.
String formatVnd(int value) => '${formatDotCount(value)}đ';

/// Khoảng giá một người: `50.000–120.000đ`. Rỗng khi chưa có dữ liệu giá.
String formatFoodPriceRange(FoodItem food) {
  if (food.priceMinVnd <= 0 && food.priceMaxVnd <= 0) return '';
  if (food.priceMaxVnd <= 0 || food.priceMaxVnd == food.priceMinVnd) {
    return formatVnd(food.priceMinVnd);
  }
  if (food.priceMinVnd <= 0) return formatVnd(food.priceMaxVnd);
  return '${formatDotCount(food.priceMinVnd)}–${formatVnd(food.priceMaxVnd)}';
}

/// Khoảng cách: `0.6` -> `0,6 km`. Rỗng khi chưa có dữ liệu.
String formatDistanceKm(double km) {
  if (km <= 0) return '';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}
