import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Cache đĩa dùng chung cho ảnh mạng (C10 — Đợt 3).
///
/// Ảnh feed / place detail / avatar đều đi qua [AppImage] nên chỉ cần một
/// cache manager duy nhất ở đây là cả app dùng cache đĩa:
///
/// - Lần tải đầu: tải qua mạng, ghi file vào thư mục cache của hệ thống.
/// - Lần sau (kể cả sau khi tắt/mở lại app): đọc file đĩa, không gọi mạng.
/// - File hết hạn sau 30 ngày không dùng (`stalePeriod`) hoặc khi cache
///   vượt 200 file thì file cũ nhất bị xóa trước.
///
/// Trên Android/iOS, `Config` mặc định lưu metadata bằng sqflite; trên
/// Linux/macOS dùng file JSON. Muốn test thì truyền một [CacheManager]
/// riêng vào `AppImage(cacheManager: ...)` — xem `test/c10_image_cache_test.dart`.
class AppImageCache {
  AppImageCache._();

  static const String cacheKey = 'appImageCache';

  static final CacheManager instance = CacheManager(
    Config(
      cacheKey,
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 200,
    ),
  );
}
