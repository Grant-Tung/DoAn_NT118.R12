import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';

/// Hội thoại hiện tại với trợ lý Pengoo — khớp `AssistantThreadOut`
/// backend (`GET /v1/api/assistant/conversation`).
///
/// Backend MOCK: trả thread mới nhất của tôi, chưa có thì tạo mới
/// ("Hội thoại mới"). Khác với `GET /assistant/conversations` (danh sách
/// thread, đã nối ở chat) — endpoint này trả đúng 1 thread hiện tại.
class AssistantConversation {
  const AssistantConversation({
    required this.id,
    this.title = 'Hội thoại mới',
    this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime? updatedAt;

  factory AssistantConversation.fromJson(Map<String, dynamic> json) =>
      AssistantConversation(
        id: (json['id'] as Object?)?.toString() ?? '',
        title: (json['title'] as String?) ?? 'Hội thoại mới',
        updatedAt: json['updatedAt'] is String
            ? DateTime.tryParse(json['updatedAt'] as String)
            : null,
      );
}

abstract interface class AssistantRepository {
  /// Hội thoại trợ lý hiện tại của tôi.
  Future<AssistantConversation> getCurrentConversation();
}

class MockAssistantRepository implements AssistantRepository {
  @override
  Future<AssistantConversation> getCurrentConversation() async =>
      const AssistantConversation(id: 'thread_mock', title: 'Hội thoại mới');
}

class RemoteAssistantRepository implements AssistantRepository {
  RemoteAssistantRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<AssistantConversation> getCurrentConversation() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.assistantConversation,
    );
    return AssistantConversation.fromJson(res.data ?? const {});
  }
}

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) {
  if (EnvConfig.useMock) return MockAssistantRepository();
  return RemoteAssistantRepository(ref.watch(dioClientProvider));
});
