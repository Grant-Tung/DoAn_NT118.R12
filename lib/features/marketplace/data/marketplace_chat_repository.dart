import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';

/// Số tin nhắn chưa đọc trong chat đối tác Marketplace
/// (`GET /v1/api/marketplace-chat/conversations/unread-count`).
///
/// LƯU Ý backend: endpoint hiện LUÔN trả `{count: 0}` vì chưa có model
/// đánh dấu đã đọc (SUY LUẬN). Provider chỉ hiển thị số server trả —
/// KHÔNG tự đếm tin nhắn phía client để giả vờ có số chưa đọc.
abstract interface class MarketplaceChatRepository {
  Future<int> getUnreadCount();
}

class MockMarketplaceChatRepository implements MarketplaceChatRepository {
  @override
  Future<int> getUnreadCount() async => 0;
}

class RemoteMarketplaceChatRepository
    implements MarketplaceChatRepository {
  RemoteMarketplaceChatRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<int> getUnreadCount() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.marketplaceChatUnreadCount,
    );
    return (res.data?['count'] as num?)?.toInt() ?? 0;
  }
}

final marketplaceChatRepositoryProvider =
    Provider<MarketplaceChatRepository>((ref) {
      if (EnvConfig.useMock) return MockMarketplaceChatRepository();
      return RemoteMarketplaceChatRepository(ref.watch(dioClientProvider));
    });
