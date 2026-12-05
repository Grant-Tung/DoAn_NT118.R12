import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cache JSON đã xem để dùng khi mất mạng (P1-10).
///
/// Lưu bằng `shared_preferences` (đã có sẵn trong app) thay vì thêm
/// `sqflite`: dữ liệu cache ở đây chỉ là JSON response của 3 màn chính
/// (trips, places, feed) nên không cần truy vấn SQL. TTL mặc định 7 ngày.
class OfflineCache {
  OfflineCache._();

  static final OfflineCache instance = OfflineCache._();

  static const String _prefix = 'offline_cache:';
  static const Duration defaultTtl = Duration(days: 7);

  /// True khi lỗi là lỗi mạng (mất mạng/timeout) — các lỗi này mới được
  /// phép rơi về cache; lỗi 4xx/5xx từ server thì không.
  static bool isNetworkError(Object e) {
    if (e is DioException) {
      return e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          (e.type == DioExceptionType.unknown && e.error is SocketException);
    }
    return e is SocketException;
  }

  String _key(String key) => '$_prefix$key';

  /// Lưu JSON thô (đã `jsonEncode` được) kèm thời điểm lưu.
  Future<void> put(String key, Object? json) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'data': json,
    });
    await prefs.setString(_key(key), payload);
  }

  /// Đọc cache, trả null khi chưa có hoặc đã quá [ttl].
  Future<dynamic> get(String key, {Duration ttl = defaultTtl}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(key));
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = decoded['savedAt'] as int? ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - savedAt;
      if (age >= ttl.inMilliseconds) return null;
      return decoded['data'];
    } catch (_) {
      return null;
    }
  }

  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(key));
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
      await prefs.remove(key);
    }
  }
}
