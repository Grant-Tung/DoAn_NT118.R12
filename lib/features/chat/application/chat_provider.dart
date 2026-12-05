import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';

class ChatNotifier extends Notifier<List<ChatConversation>> {
  @override
  List<ChatConversation> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    try {
      state = await ref.read(chatRepositoryProvider).getConversations();
    } catch (_) {}
  }

  /// Mở chat Pengoo (§6.2-11): lấy thread Pengoo của tôi (server tự
  /// tạo nếu chưa có), đưa lên đầu danh sách rồi trả về id để màn hình
  /// điều hướng tới `/chat/:id`. Trả về null khi không tạo được
  /// (mất mạng) — màn hình tự báo lỗi thay vì mở màn trắng.
  Future<String?> startPengooChat() async {
    final existing = state.cast<ChatConversation?>().firstWhere(
      (c) => c?.isAi ?? false,
      orElse: () => null,
    );
    if (existing != null) return existing.id;
    try {
      final thread = await ref
          .read(chatRepositoryProvider)
          .getOrCreatePengooThread();
      if (thread.id.isEmpty) return null;
      state = [thread, ...state];
      return thread.id;
    } catch (_) {
      return null;
    }
  }

  void markRead(String convId) {
    state = state
        .map((c) => c.id == convId ? c.copyWith(unreadCount: 0) : c)
        .toList();
  }

  Future<void> sendMessage(String convId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final conv = state.cast<ChatConversation?>().firstWhere(
      (c) => c?.id == convId,
      orElse: () => null,
    );
    if (conv == null) return;

    try {
      final res = await ref
          .read(chatRepositoryProvider)
          .sendMessage(convId: convId, text: trimmed, isAi: conv.isAi);
      state = state.map((c) {
        if (c.id != convId) return c;
        final nextMsgs = [
          ...c.messages,
          res.userMessage,
          if (res.aiReply != null) res.aiReply!,
        ];
        final last = res.aiReply?.text ?? res.userMessage.text;
        return c.copyWith(
          lastMessage: last,
          timeLabel: 'Vừa xong',
          messages: nextMsgs,
        );
      }).toList();
    } catch (_) {}
  }
}

final chatProvider = NotifierProvider<ChatNotifier, List<ChatConversation>>(
  ChatNotifier.new,
);
