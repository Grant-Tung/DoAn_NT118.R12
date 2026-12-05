import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'trip_realtime_client.dart';

/// State realtime WS expose qua Riverpod.
///
/// GIỚI HẠN: backend `/v1/api/ws` hiện chỉ echo + ping/pong (xem
/// [TripRealtimeClient]) — `lastMessage` vì vậy chỉ có thể là `pong`
/// hoặc `echo`, chưa có event realtime theo trip.
class TripRealtimeState {
  const TripRealtimeState({
    this.status = TripRealtimeStatus.disconnected,
    this.lastMessage,
    this.reconnectAttempts = 0,
  });

  final TripRealtimeStatus status;
  final TripRealtimeMessage? lastMessage;
  final int reconnectAttempts;

  TripRealtimeState copyWith({
    TripRealtimeStatus? status,
    TripRealtimeMessage? lastMessage,
    int? reconnectAttempts,
  }) => TripRealtimeState(
    status: status ?? this.status,
    lastMessage: lastMessage ?? this.lastMessage,
    reconnectAttempts: reconnectAttempts ?? this.reconnectAttempts,
  );
}

class TripRealtimeNotifier extends Notifier<TripRealtimeState> {
  StreamSubscription<TripRealtimeStatus>? _statusSub;
  StreamSubscription<TripRealtimeMessage>? _messageSub;

  @override
  TripRealtimeState build() {
    final client = ref.watch(tripRealtimeClientProvider);
    _statusSub = client.statusStream.listen((status) {
      state = state.copyWith(status: status);
    });
    _messageSub = client.messageStream.listen((message) {
      state = state.copyWith(lastMessage: message);
    });
    ref.onDispose(() {
      unawaited(_statusSub?.cancel());
      unawaited(_messageSub?.cancel());
    });
    return TripRealtimeState(status: client.status);
  }

  /// Kết nối WS (tự reconnect khi rớt). Không làm gì khi đang ở chế độ
  /// mock (chưa có base URL) — client sẽ báo `failed`.
  Future<void> connect() =>
      ref.read(tripRealtimeClientProvider).connect();

  /// Ngắt kết nối chủ động.
  Future<void> disconnect() =>
      ref.read(tripRealtimeClientProvider).disconnect();

  /// Gửi ping thủ công (server trả `pong`).
  void ping() => ref.read(tripRealtimeClientProvider).ping();
}

final tripRealtimeProvider =
    NotifierProvider<TripRealtimeNotifier, TripRealtimeState>(
      TripRealtimeNotifier.new,
    );
