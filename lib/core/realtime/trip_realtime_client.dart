import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/api_config.dart';
import '../config/env_config.dart';
import '../storage/secure_storage_service.dart';

/// Trạng thái kết nối WebSocket (`/v1/api/ws`).
enum TripRealtimeStatus {
  /// Chưa kết nối (ban đầu / đã ngắt chủ động).
  disconnected,

  /// Đang bắt tay kết nối.
  connecting,

  /// Đã kết nối, đang nhận message.
  connected,

  /// Mất kết nối, đang chờ thử lại (backoff).
  reconnecting,

  /// Hết số lần thử lại / lỗi không phục hồi được.
  failed,
}

/// 1 message nhận từ server qua WS.
class TripRealtimeMessage {
  const TripRealtimeMessage({required this.type, this.data, this.raw});

  /// "pong" | "echo" | ... (xem ghi chú giới hạn ở [TripRealtimeClient]).
  final String type;
  final dynamic data;

  /// JSON thô nhận được (để debug).
  final String? raw;

  factory TripRealtimeMessage.fromJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return TripRealtimeMessage(
          type: decoded['type'] as String? ?? 'unknown',
          data: decoded['data'],
          raw: raw,
        );
      }
    } catch (_) {}
    return TripRealtimeMessage(type: 'unknown', raw: raw);
  }
}

/// Client WebSocket tối thiểu cho `/v1/api/ws` (dùng `dart:io`, KHÔNG
/// thêm dependency `web_socket_channel` vì chưa có trong pubspec).
///
/// GIỚI HẠN backend (ghi rõ — xem `backend/app/routers/system.py`):
/// server CHỈ echo + ping/pong, KHÔNG có broadcast theo trip room hay
/// `TripRealtimeEvent`. Client này vì vậy CHỈ xử lý 2 loại message:
/// - `{"type": "pong"}` — trả lời ping (client tự ping mỗi 30s).
/// - `{"type": "echo", "data": ...}` — server gửi lại đúng message client
///   vừa gửi.
/// KHÔNG bịa thêm loại message nào (vd: không có `trip_update`,
/// `member_joined`...). Khi backend bổ sung realtime thật thì mở rộng
/// thêm tại [TripRealtimeMessage].
///
/// Auth: token JWT lấy từ `SecureStorageService`, truyền qua query param
/// `?token=...` (theo handler backend — token sai/thiếu thì server đóng
/// kết nối code 4401). Không hardcode key/token.
class TripRealtimeClient {
  TripRealtimeClient(this._secureStorage);

  final SecureStorageService _secureStorage;

  WebSocket? _socket;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  StreamSubscription<dynamic>? _subscription;

  var _wantsConnection = false;
  var _reconnectAttempts = 0;
  var _disposed = false;

  static const _pingInterval = Duration(seconds: 30);
  static const _maxBackoff = Duration(seconds: 30);

  final _statusController =
      StreamController<TripRealtimeStatus>.broadcast();
  final _messageController =
      StreamController<TripRealtimeMessage>.broadcast();

  /// Stream trạng thái kết nối (để provider expose qua Riverpod).
  Stream<TripRealtimeStatus> get statusStream => _statusController.stream;

  /// Stream message nhận từ server (pong/echo).
  Stream<TripRealtimeMessage> get messageStream => _messageController.stream;

  TripRealtimeStatus _status = TripRealtimeStatus.disconnected;
  TripRealtimeStatus get status => _status;

  void _setStatus(TripRealtimeStatus next) {
    _status = next;
    if (!_statusController.isClosed) _statusController.add(next);
  }

  /// URL WS suy ra từ `EnvConfig.apiBaseUrl` (`http` -> `ws`,
  /// `https` -> `wss`). Trả `null` khi chưa cấu hình base URL (chế độ
  /// mock) — khi đó không kết nối.
  static Uri? wsUri({required String token}) {
    final base = EnvConfig.apiBaseUrl;
    if (base.isEmpty) return null;
    final httpUri = Uri.tryParse(base);
    if (httpUri == null || !httpUri.hasScheme) return null;
    final scheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
    return httpUri.replace(
      scheme: scheme,
      path: '${httpUri.path}${ApiConfig.ws}',
      queryParameters: {'token': token},
    );
  }

  /// Bắt đầu kết nối (và tự reconnect khi rớt mạng).
  Future<void> connect() async {
    if (_disposed) return;
    _wantsConnection = true;
    _reconnectAttempts = 0;
    await _connectOnce();
  }

  Future<void> _connectOnce() async {
    if (_disposed || !_wantsConnection) return;
    _setStatus(
      _reconnectAttempts == 0
          ? TripRealtimeStatus.connecting
          : TripRealtimeStatus.reconnecting,
    );
    final token = await _secureStorage.getAccessToken();
    if (token == null || token.isEmpty) {
      _setStatus(TripRealtimeStatus.failed);
      return;
    }
    final uri = wsUri(token: token);
    if (uri == null) {
      _setStatus(TripRealtimeStatus.failed);
      return;
    }
    try {
      _socket = await WebSocket.connect(uri.toString());
      _reconnectAttempts = 0;
      _setStatus(TripRealtimeStatus.connected);
      _startPing();
      _subscription = _socket!.listen(
        (event) {
          if (event is String) {
            final msg = TripRealtimeMessage.fromJson(event);
            if (!_messageController.isClosed) {
              _messageController.add(msg);
            }
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: () => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  /// Gửi ping — server trả `{"type": "pong"}`.
  void ping() => sendJson(const {'type': 'ping'});

  /// Gửi 1 message JSON (server echo lại đúng nội dung).
  void sendJson(Map<String, dynamic> message) {
    final socket = _socket;
    if (socket == null || _status != TripRealtimeStatus.connected) return;
    socket.add(jsonEncode(message));
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(_pingInterval, (_) => ping());
  }

  void _scheduleReconnect() {
    if (_disposed || !_wantsConnection) return;
    _stopSocketOnly();
    _reconnectAttempts++;
    // Backoff mũ: 1s, 2s, 4s, 8s, 16s, tối đa 30s.
    var delaySeconds = 1 << (_reconnectAttempts - 1);
    if (delaySeconds > _maxBackoff.inSeconds) {
      delaySeconds = _maxBackoff.inSeconds;
    }
    _setStatus(TripRealtimeStatus.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), _connectOnce);
  }

  void _stopSocketOnly() {
    _pingTimer?.cancel();
    _pingTimer = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(_socket?.close());
    _socket = null;
  }

  /// Ngắt kết nối chủ động (không reconnect nữa).
  Future<void> disconnect() async {
    _wantsConnection = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _stopSocketOnly();
    _setStatus(TripRealtimeStatus.disconnected);
  }

  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _statusController.close();
    await _messageController.close();
  }
}

final tripRealtimeClientProvider = Provider<TripRealtimeClient>(
  (ref) => TripRealtimeClient(ref.watch(secureStorageProvider)),
);
