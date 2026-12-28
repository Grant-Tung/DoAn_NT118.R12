import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../trip_detail/data/trip_repository.dart';
import 'chat_models.dart';
import 'trip_group_chat.dart';

abstract interface class ChatRepository {
  Future<List<ChatConversation>> getConversations();

  /// Thread Grunt của tôi: `GET /assistant/conversation`
  /// trả thread mới nhất, chưa có thì server tự tạo mới — để màn Trò
  /// chuyện luôn có lối vào chat Grunt thay vì trống trơn khi
  /// `GET /assistant/conversations` trả `[]`.
  Future<ChatConversation> getOrCreateGruntThread();

  /// Phòng chat của một chuyến đi (gắn `tripId`), gồm thành viên, tin
  /// mẫu theo chuyến và tin đã gửi lưu local. Trả null khi không tìm
  /// thấy chuyến. Dùng khi mở từ nút Chat ở chi tiết chuyến, kể cả
  /// chuyến đi một mình chưa có trong danh sách Chat.
  Future<ChatConversation?> getTripGroupConversation(String tripId);

  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,

    /// Có giá trị khi gửi trong nhóm chat theo chuyến: tin được lưu
    /// local vào `tp_v1_messages` kèm `tripId` này.
    String? tripId,
  });
}

class MockChatRepository implements ChatRepository {
  MockChatRepository({LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final LocalDemoStore _store;

  @override
  Future<List<ChatConversation>> getConversations() async {
    // Nhóm chat của các chuyến chung lấy từ chính danh sách chuyến
    // (mẫu + chuyến đã lưu local), không còn nhóm Huế viết cứng.
    var groups = const <ChatConversation>[];
    try {
      final trips = await MockTripRepository(store: _store).loadLocalTrips();
      groups = await loadTripGroupConversations(trips, _store);
    } catch (_) {
      groups = const [];
    }
    return [
    ChatConversation(
      id: 'conv_grunt',
      title: 'Grunt',
      lastMessage: 'Chào bạn, mình là Grunt — bạn đồng hành du lịch của bạn!',
      timeLabel: 'Th 6',
      category: 'AI',
      isAi: true,
      messages: [
        ChatMessage(
          id: 'm1',
          senderName: 'Grunt',
          isMe: false,
          text:
              'Chào bạn, mình là Grunt — bạn muốn mình gợi ý quán ăn, lịch trình hay xem thời tiết điểm đến nào?',
          timeLabel: '09:00',
        ),
      ],
    ),
      ...groups,
    if (LocalDemoStore.isDefaultDemoAccount)
      ChatConversation(
        id: 'conv_friend',
        title: 'Matchaa',
        lastMessage: 'Cuối tuần đi cafe Hồ Tây không?',
        timeLabel: '10:05',
        category: 'Tin nhắn',
        unreadCount: 1,
        messages: [
          ChatMessage(
            id: 'm4',
            senderName: 'Matchaa',
            isMe: false,
            text: 'Cuối tuần đi cafe Hồ Tây không?',
            timeLabel: '10:05',
          ),
        ],
      )
    else
      ChatConversation(
        id: 'conv_friend_${LocalDemoStore.activeUserScope ?? "user"}',
        title: 'Công Tùng',
        lastMessage: 'Chuyến Đà Lạt sắp tới có rủ thêm ai không bạn?',
        timeLabel: '09:30',
        category: 'Tin nhắn',
        unreadCount: 1,
        messages: [
          ChatMessage(
            id: 'm_alt_1',
            senderName: 'Công Tùng',
            isMe: false,
            text: 'Chuyến Đà Lạt sắp tới có rủ thêm ai không bạn?',
            timeLabel: '09:30',
          ),
        ],
      ),
    ];
  }

  @override
  Future<ChatConversation> getOrCreateGruntThread() async =>
      (await getConversations()).firstWhere((c) => c.isAi);

  @override
  Future<ChatConversation?> getTripGroupConversation(String tripId) async {
    final tripRepo = MockTripRepository(store: _store);
    // getPublicTrip của mock tìm trong chuyến của tôi (đã gộp bản lưu
    // local) rồi tới chuyến công khai mẫu — đủ cho cả chuyến tự tạo.
    final trip = await tripRepo.getPublicTrip(tripId);
    if (trip == null) return null;
    return buildTripGroupConversation(trip, _store);
  }

  @override
  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,
    String? tripId,
  }) async {
    // Nhóm chat theo chuyến: lưu local vào tp_v1_messages, không có
    // phản hồi tự động như chat Grunt.
    if (tripId != null) {
      final userMsg = await persistTripMessage(
        _store,
        tripId: tripId,
        text: text,
      );
      return (userMessage: userMsg, aiReply: null);
    }
    final userMsg = ChatMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      senderName: 'Bạn',
      isMe: true,
      text: text,
      timeLabel: 'Vừa xong',
    );
    if (!isAi) return (userMessage: userMsg, aiReply: null);

    final lower = text.toLowerCase();
    final ChatMessage aiMsg;
    if (lower.contains('ăn') || lower.contains('quán')) {
      aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'Grunt',
        isMe: false,
        text:
            'Gợi ý cho bạn: Bún chả 74 Hàng Quạt (Hà Nội) hoặc Cơm niêu Chạn (Huế). Bạn có muốn thêm vào lịch trình không?',
        timeLabel: 'Vừa xong',
        proposalTitle: 'Đề xuất: Cơm niêu Chạn · Huế',
        proposalSubtitle: '4.6★ · Ước tính 150 N đ/người',
      );
    } else if (lower.contains('thời tiết')) {
      aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'Grunt',
        isMe: false,
        text:
            'Thời tiết hôm nay khá dễ chịu (24–27°C, nắng nhẹ), rất hợp để đi tham quan ngoài trời!',
        timeLabel: 'Vừa xong',
      );
    } else {
      aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'Grunt',
        isMe: false,
        text:
            'Mình đã ghi nhận yêu cầu "$text". Bạn có thể mở mục Tạo lịch trình AI để mình xếp chi tiết từng ngày nhé!',
        timeLabel: 'Vừa xong',
        proposalTitle: 'Đề xuất lịch trình 3N2D',
        proposalSubtitle: 'Tối ưu theo khung giờ & khoảng cách',
      );
    }
    return (userMessage: userMsg, aiReply: aiMsg);
  }
}

class RemoteChatRepository implements ChatRepository {
  RemoteChatRepository(this._dioClient, {LocalDemoStore? store})
    : _store = store ?? LocalDemoStore();

  final DioClient _dioClient;

  /// Nhóm chat theo chuyến là dữ liệu demo lưu trên máy (server chưa có
  /// endpoint nhóm chat), kể cả khi phần còn lại chạy qua API thật.
  final LocalDemoStore _store;

  @override
  Future<List<ChatConversation>> getConversations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.assistantConversations,
    );
    return (res.data ?? const [])
        .map((raw) => _threadToConversation(raw as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ChatConversation> getOrCreateGruntThread() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.assistantConversation,
    );
    return _threadToConversation(res.data ?? const {});
  }

  @override
  Future<ChatConversation?> getTripGroupConversation(String tripId) async {
    final trip = await MockTripRepository(
      store: _store,
    ).getPublicTrip(tripId);
    if (trip == null) return null;
    return buildTripGroupConversation(trip, _store);
  }

  @override
  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,
    String? tripId,
  }) async {
    if (tripId != null) {
      final userMsg = await persistTripMessage(
        _store,
        tripId: tripId,
        text: text,
      );
      return (userMessage: userMsg, aiReply: null);
    }
    final userMsg = ChatMessage(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      senderName: 'Bạn',
      isMe: true,
      text: text,
      timeLabel: 'Vừa xong',
    );
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.assistantConversations}/$convId/messages',
      data: {'text': text},
    );
    final m = res.data ?? const {};
    final prop = m['proposal'] as Map<String, dynamic>?;
    final aiMsg = ChatMessage(
      id: m['id'] as String? ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
      senderName: 'Grunt',
      isMe: false,
      text: (m['text'] as String?) ?? '',
      timeLabel: 'Vừa xong',
      proposalTitle: prop?['title'] as String?,
      proposalSubtitle: prop?['description'] as String?,
    );
    return (userMessage: userMsg, aiReply: aiMsg);
  }
}

/// Map 1 assistant thread (`AssistantThreadOut`: id, title, turns[])
/// thành [ChatConversation] hiển thị trong inbox.
ChatConversation _threadToConversation(Map<String, dynamic> m) {
  final turns = (m['turns'] as List<dynamic>? ?? const []).map((t) {
    final tm = t as Map<String, dynamic>;
    final role = tm['role'] as String? ?? 'assistant';
    final prop = tm['proposal'] as Map<String, dynamic>?;
    return ChatMessage(
      id: tm['id'] as String? ?? '',
      senderName: role == 'user' ? 'Bạn' : 'Grunt',
      isMe: role == 'user',
      text: tm['text'] as String? ?? '',
      timeLabel: 'Gần đây',
      proposalTitle: prop?['title'] as String?,
      proposalSubtitle: prop?['description'] as String?,
    );
  }).toList();
  final last = turns.isNotEmpty ? turns.last.text : 'Bắt đầu trò chuyện';
  final rawTitle = m['title'] as String?;
  return ChatConversation(
    id: m['id'] as String? ?? '',
    // Thread mới server đặt tên mặc định 'Hội thoại mới' — hiển thị
    // tên trợ lý 'Grunt' cho rõ đây là chat với Grunt.
    title:
        (rawTitle != null && rawTitle.isNotEmpty && rawTitle != 'Hội thoại mới')
        ? rawTitle
        : 'Grunt',
    lastMessage: last,
    timeLabel: 'Hôm nay',
    category: 'AI',
    isAi: true,
    messages: turns,
  );
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  // Không watch auth ở đây: đổi tài khoản đã invalidate chatProvider
  // từ AuthNotifier, và watch auth kéo theo prefsServiceProvider
  // (chưa override là crash màn chat).
  if (EnvConfig.useMock) return MockChatRepository();
  return RemoteChatRepository(ref.watch(dioClientProvider));
});
