import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'grunt_engine.dart';

export 'grunt_engine.dart'
    show
        GruntAssistantService,
        GruntLocalEngine,
        GruntReply,
        GruntSuggestion,
        GruntSuggestionKind,
        gruntAssistantServiceProvider,
        gruntQuickQuestions;

/// Hội thoại hiện tại với trợ lý Grunt — khớp `AssistantThreadOut`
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

  /// Hỏi Grunt một câu và nhận câu trả lời kèm thẻ gợi ý bấm được.
  ///
  /// Bộ phản hồi local là đường chính; API AI thật chỉ được gọi khi
  /// có đủ cấu hình `--dart-define` (key + base URL + model), lỗi
  /// hoặc timeout 8 giây thì tự chuyển về local, không báo lỗi.
  /// [contextCity] là thành phố của lượt hỏi trước để Grunt nhớ ngữ
  /// cảnh khi câu hỏi không nhắc tên thành phố.
  Future<GruntReply> askGrunt(String question, {String? contextCity});
}

class MockAssistantRepository implements AssistantRepository {
  MockAssistantRepository({GruntAssistantService? gruntService})
    : _gruntService = gruntService ?? GruntAssistantService();

  final GruntAssistantService _gruntService;

  @override
  Future<AssistantConversation> getCurrentConversation() async =>
      const AssistantConversation(id: 'thread_mock', title: 'Hội thoại mới');

  @override
  Future<GruntReply> askGrunt(String question, {String? contextCity}) =>
      _gruntService.reply(question, contextCity: contextCity);
}

class RemoteAssistantRepository implements AssistantRepository {
  RemoteAssistantRepository(
    this._dioClient, {
    GruntAssistantService? gruntService,
  }) : _gruntService = gruntService ?? GruntAssistantService();

  final DioClient _dioClient;
  final GruntAssistantService _gruntService;

  @override
  Future<AssistantConversation> getCurrentConversation() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.assistantConversation,
    );
    return AssistantConversation.fromJson(res.data ?? const {});
  }

  /// Câu trả lời của Grunt không đi qua backend app: vẫn dùng bộ
  /// local, hoặc API AI do người dùng cấu hình qua `--dart-define`
  /// nếu có đủ key + base URL + model.
  @override
  Future<GruntReply> askGrunt(String question, {String? contextCity}) =>
      _gruntService.reply(question, contextCity: contextCity);
}

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) {
  final gruntService = ref.watch(gruntAssistantServiceProvider);
  if (EnvConfig.useMock) {
    return MockAssistantRepository(gruntService: gruntService);
  }
  return RemoteAssistantRepository(
    ref.watch(dioClientProvider),
    gruntService: gruntService,
  );
});
