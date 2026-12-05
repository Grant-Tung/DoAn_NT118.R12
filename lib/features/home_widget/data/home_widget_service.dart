import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// Đồng bộ dữ liệu lên widget màn hình chính Android (P2-4).
///
/// Dùng package `home_widget` (RemoteViews/AppWidgetProvider truyền thống —
/// KHÔNG phải Jetpack Glance; đặc tả ghi Glance 2×2 nhưng làm Glance thuần
/// cần viết toàn bộ bằng Kotlin, trong khi `home_widget` đã đủ cho widget
/// hiển thị chuyến sắp tới + sao). Dữ liệu được lưu qua
/// `HomeWidget.saveWidgetData` rồi gọi `updateWidget` để vẽ lại.
///
/// Widget chỉ là tính năng phụ: mọi lỗi (chạy trên nền tảng không hỗ trợ,
/// chưa cấp quyền widget...) đều được nuốt để không làm hỏng luồng chính.
/// Chưa kiểm chứng trên máy thật (VM không build được APK) — cần build trên
/// PC và thêm widget ra màn hình chính để kiểm tra. Xem MEMORY.md §16.
class HomeWidgetService {
  static const _tripTitleKey = 'trip_title';
  static const _tripDatesKey = 'trip_dates';
  static const _starsKey = 'stars';

  String? _tripTitle;
  String? _tripDates;
  int _stars = 0;

  /// Cập nhật chuyến đi hiển thị trên widget (null = chưa có chuyến nào).
  Future<void> updateTrip({required String? title, required String? dates}) async {
    _tripTitle = title;
    _tripDates = dates;
    await _saveAndUpdate();
  }

  /// Cập nhật số sao hiển thị trên widget.
  Future<void> updateStars(int stars) async {
    _stars = stars;
    await _saveAndUpdate();
  }

  Future<void> _saveAndUpdate() async {
    try {
      await HomeWidget.saveWidgetData<String>(
        _tripTitleKey,
        _tripTitle ?? 'Chưa có chuyến đi',
      );
      await HomeWidget.saveWidgetData<String>(_tripDatesKey, _tripDates ?? '');
      await HomeWidget.saveWidgetData<int>(_starsKey, _stars);
      await HomeWidget.updateWidget(
        qualifiedAndroidName: 'app.ondetour.goroute_fe.HomeWidgetProvider',
      );
    } catch (_) {
      // Xem ghi chú đầu file.
    }
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (_) => HomeWidgetService(),
);
