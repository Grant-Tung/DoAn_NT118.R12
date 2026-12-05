import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Trạng thái mạng (P1-10) — dùng `connectivity_plus` để biết máy có mạng
/// hay không. Lưu ý: "có mạng" ở đây là có kết nối (wifi/mobile), không
/// đảm bảo gọi được tới server; lỗi gọi server vẫn xử lý ở repository.
class ConnectivityService {
  ConnectivityService() {
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      _controller.add(!results.contains(ConnectivityResult.none));
    });
    unawaited(_init());
  }

  final _controller = StreamController<bool>.broadcast();
  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  Stream<bool> get onConnectivityChanged => _controller.stream;

  Future<void> _init() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _isOnline = !results.contains(ConnectivityResult.none);
      _controller.add(_isOnline);
    } catch (_) {
      // Không đọc được trạng thái mạng thì mặc định coi là có mạng để
      // app vẫn thử gọi server như bình thường.
    }
  }

  /// Kiểm tra lại ngay (dùng cho nút "Thử lại" trên banner).
  Future<bool> refresh() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _isOnline = !results.contains(ConnectivityResult.none);
    } catch (_) {}
    _controller.add(_isOnline);
    return _isOnline;
  }

  void dispose() {
    unawaited(_subscription.cancel());
    unawaited(_controller.close());
  }
}

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});
