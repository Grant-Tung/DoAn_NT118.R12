import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'chat_models.dart';

abstract interface class ChatRepository {
  Future<List<ChatConversation>> getConversations();
  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,
  });
}

class MockChatRepository implements ChatRepository {
  @override
  Future<List<ChatConversation>> getConversations() async => const [
    ChatConversation(
      id: 'conv_pengoo',
      title: 'Pengoo',
      lastMessage: 'Chào bạn, mình là Pengoo — bạn đồng hành du lịch của bạn!',
      timeLabel: 'Th 6',
      category: 'AI',
      isAi: true,
      messages: [
        ChatMessage(
          id: 'm1',
          senderName: 'Pengoo',
          isMe: false,
          text:
              'Chào bạn, mình là Pengoo 🐧 — bạn muốn mình gợi ý quán ăn, lịch trình hay xem thời tiết điểm đến nào?',
          timeLabel: '09:00',
        ),
      ],
    ),
    ChatConversation(
      id: 'conv_hue_group',
      title: 'Nhóm Huế 3N2D 2026',
      lastMessage: 'Kim: Mọi người nhớ mang nón lá nhé!',
      timeLabel: '14:20',
      category: 'Nhóm',
      unreadCount: 2,
      messages: [
        ChatMessage(
          id: 'm2',
          senderName: 'Kim',
          isMe: false,
          text: 'Mọi người nhớ mang nón lá nhé!',
          timeLabel: '14:20',
        ),
      ],
    ),
    ChatConversation(
      id: 'conv_partner',
      title: 'Meliá Vinpearl Hue',
      lastMessage: 'Xác nhận phòng check-in lúc 14:00.',
      timeLabel: 'Hôm qua',
      category: 'Đặt chỗ',
      messages: [
        ChatMessage(
          id: 'm3',
          senderName: 'Meliá Vinpearl Hue',
          isMe: false,
          text: 'Xác nhận phòng check-in lúc 14:00.',
          timeLabel: 'Hôm qua',
        ),
      ],
    ),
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
    ),
  ];

  @override
  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,
  }) async {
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
        senderName: 'Pengoo',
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
        senderName: 'Pengoo',
        isMe: false,
        text:
            'Thời tiết hôm nay khá dễ chịu (24–27°C, nắng nhẹ), rất hợp để đi tham quan ngoài trời!',
        timeLabel: 'Vừa xong',
      );
    } else {
      aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'Pengoo',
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
  RemoteChatRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<ChatConversation>> getConversations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.assistantConversations,
    );
    return (res.data ?? const []).map((raw) {
      final m = raw as Map<String, dynamic>;
      final turns = (m['turns'] as List<dynamic>? ?? const []).map((t) {
        final tm = t as Map<String, dynamic>;
        final role = tm['role'] as String? ?? 'assistant';
        final prop = tm['proposal'] as Map<String, dynamic>?;
        return ChatMessage(
          id: tm['id'] as String? ?? '',
          senderName: role == 'user' ? 'Bạn' : 'Pengoo',
          isMe: role == 'user',
          text: tm['text'] as String? ?? '',
          timeLabel: 'Gần đây',
          proposalTitle: prop?['title'] as String?,
          proposalSubtitle: prop?['description'] as String?,
        );
      }).toList();
      final last = turns.isNotEmpty ? turns.last.text : 'Bắt đầu trò chuyện';
      return ChatConversation(
        id: m['id'] as String? ?? '',
        title: (m['title'] as String?)?.isNotEmpty == true
            ? m['title'] as String
            : 'Pengoo AI',
        lastMessage: last,
        timeLabel: 'Hôm nay',
        category: 'AI',
        isAi: true,
        messages: turns,
      );
    }).toList();
  }

  @override
  Future<({ChatMessage userMessage, ChatMessage? aiReply})> sendMessage({
    required String convId,
    required String text,
    required bool isAi,
  }) async {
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
      senderName: 'Pengoo',
      isMe: false,
      text: (m['text'] as String?) ?? '',
      timeLabel: 'Vừa xong',
      proposalTitle: prop?['title'] as String?,
      proposalSubtitle: prop?['description'] as String?,
    );
    return (userMessage: userMsg, aiReply: aiMsg);
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  if (EnvConfig.useMock) return MockChatRepository();
  return RemoteChatRepository(ref.watch(dioClientProvider));
});
