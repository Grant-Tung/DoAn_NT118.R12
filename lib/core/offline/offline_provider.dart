import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/dio_client.dart';
import 'connectivity_service.dart';
import 'offline_queue.dart';

/// Trạng thái offline toàn app (P1-10): có mạng hay không + số thao tác
/// đang chờ đồng bộ. Khi mạng vừa trở lại, tự phát lại hàng đợi.
class OfflineState {
  const OfflineState({
    required this.isOnline,
    required this.pendingCount,
    required this.isSyncing,
    this.lastSyncError,
  });

  final bool isOnline;
  final int pendingCount;
  final bool isSyncing;
  final String? lastSyncError;

  OfflineState copyWith({
    bool? isOnline,
    int? pendingCount,
    bool? isSyncing,
    String? lastSyncError,
  }) => OfflineState(
    isOnline: isOnline ?? this.isOnline,
    pendingCount: pendingCount ?? this.pendingCount,
    isSyncing: isSyncing ?? this.isSyncing,
    lastSyncError: lastSyncError,
  );
}

class OfflineNotifier extends Notifier<OfflineState> {
  StreamSubscription<bool>? _subscription;
  bool _replaying = false;

  @override
  OfflineState build() {
    final service = ref.watch(connectivityServiceProvider);
    _subscription ??= service.onConnectivityChanged.listen((online) {
      final wasOnline = state.isOnline;
      state = state.copyWith(isOnline: online);
      if (online && !wasOnline) {
        unawaited(replayQueue());
      }
    });
    ref.onDispose(() => unawaited(_subscription?.cancel()));
    Future.microtask(_refreshPendingCount);
    return OfflineState(
      isOnline: service.isOnline,
      pendingCount: 0,
      isSyncing: false,
    );
  }

  Future<void> _refreshPendingCount() async {
    final count = await OfflineQueue.instance.count();
    state = state.copyWith(pendingCount: count);
  }

  Future<void> refreshConnectivity() async {
    final online = await ref
        .read(connectivityServiceProvider)
        .refresh();
    final wasOnline = state.isOnline;
    state = state.copyWith(isOnline: online);
    if (online && !wasOnline) {
      await replayQueue();
    }
  }

  /// Xếp 1 thao tác POST vào hàng đợi (gọi khi submit thất bại vì mất mạng).
  Future<void> enqueue(OfflineQueueOp op) async {
    await OfflineQueue.instance.enqueue(op);
    await _refreshPendingCount();
  }

  /// Phát lại toàn bộ hàng đợi theo thứ tự. Thao tác thành công thì xóa;
  /// thao tác lỗi thì dừng lại để lần sau thử tiếp (tránh gửi ồ ạt).
  Future<void> replayQueue() async {
    if (_replaying || !state.isOnline) return;
    _replaying = true;
    state = state.copyWith(isSyncing: true, lastSyncError: null);
    try {
      final ops = await OfflineQueue.instance.list();
      for (final op in ops) {
        try {
          final dio = ref.read(dioClientProvider).dio;
          await dio.request<dynamic>(
            op.path,
            data: op.body,
            options: Options(
              method: op.method,
              headers: {'X-Idempotency-Key': op.id},
            ),
          );
          await OfflineQueue.instance.remove(op.id);
        } catch (e) {
          // Dừng ở thao tác lỗi đầu tiên; lần sau (khi có mạng lại hoặc
          // bấm "Thử lại") sẽ phát tiếp từ đây.
          state = state.copyWith(lastSyncError: 'Chưa gửi được "${op.label}": $e');
          break;
        }
      }
    } finally {
      _replaying = false;
      await _refreshPendingCount();
      state = state.copyWith(isSyncing: false);
    }
  }

  /// Xóa 1 thao tác khỏi hàng đợi (người dùng tự hủy).
  Future<void> discard(String id) async {
    await OfflineQueue.instance.remove(id);
    await _refreshPendingCount();
  }
}

final offlineProvider = NotifierProvider<OfflineNotifier, OfflineState>(
  OfflineNotifier.new,
);
