import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Một thao tác tạo mới (POST) được xếp hàng khi mất mạng, phát lại khi
/// có mạng (P1-10).
///
/// Mỗi thao tác có `id` duy nhất (uuid theo thời gian) và được gửi kèm
/// header `X-Idempotency-Key` khi phát lại để server (nếu hỗ trợ) không
/// tạo trùng. Tên header thật của app gốc **chưa biết** (chưa có traffic)
/// nên đây là lựa chọn tự quyết — server backend-full hiện tại bỏ qua
/// header này, thao tác vẫn chạy nhưng không được chống trùng phía server.
class OfflineQueueOp {
  const OfflineQueueOp({
    required this.id,
    required this.method,
    required this.path,
    required this.body,
    required this.label,
    required this.createdAt,
  });

  factory OfflineQueueOp.fromJson(Map<String, dynamic> json) =>
      OfflineQueueOp(
        id: json['id'] as String? ?? '',
        method: json['method'] as String? ?? 'POST',
        path: json['path'] as String? ?? '',
        body: (json['body'] as Map?)?.cast<String, dynamic>() ?? const {},
        label: json['label'] as String? ?? '',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );

  final String id;
  final String method;
  final String path;
  final Map<String, dynamic> body;
  final String label;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'method': method,
    'path': path,
    'body': body,
    'label': label,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// Hàng đợi thao tác offline, lưu bằng `shared_preferences`.
class OfflineQueue {
  OfflineQueue._();

  static final OfflineQueue instance = OfflineQueue._();

  static const String _key = 'offline_queue_v1';

  String newId() =>
      'q_${DateTime.now().millisecondsSinceEpoch}_${_counter++}';
  static int _counter = 0;

  Future<List<OfflineQueueOp>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(OfflineQueueOp.fromJson)
          .where((op) => op.id.isNotEmpty && op.path.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save(List<OfflineQueueOp> ops) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(ops.map((op) => op.toJson()).toList()),
    );
  }

  Future<List<OfflineQueueOp>> list() => _load();

  Future<int> count() async => (await _load()).length;

  Future<void> enqueue(OfflineQueueOp op) async {
    final ops = await _load();
    ops.add(op);
    await _save(ops);
  }

  Future<void> remove(String id) async {
    final ops = await _load();
    ops.removeWhere((op) => op.id == id);
    await _save(ops);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
