import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';

class ChatNotifier extends Notifier<List<ChatConversation>> {
  @override
  List<ChatConversation> build() {
    ref.watch(chatRepositoryProvider);
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    try {
      final loaded = await ref.read(chatRepositoryProvider).getConversations();
      // Giữ lại phòng chat chuyến đã mở từ chi tiết chuyến (chuyến đi
      // một mình không nằm trong danh sách Chat) để lần tải lại này
      // không làm mất phòng đang xem.
      final loadedIds = loaded.map((c) => c.id).toSet();
      state = [
        ...loaded,
        ...state.where(
          (c) => c.tripId != null && !loadedIds.contains(c.id),
        ),
      ];
    } catch (_) {}
  }

  /// Mở phòng chat của một chuyến: phòng đã có trong danh sách thì dùng
  /// luôn, chưa có (chuyến đi một mình, hoặc danh sách Chat chưa tải
  /// xong) thì dựng phòng từ dữ liệu chuyến + tin đã lưu local rồi đưa
  /// vào danh sách. Trả về id hội thoại để điều hướng, null khi không
  /// tìm thấy chuyến.
  Future<String?> ensureTripChat(String tripId) async {
    final existing = state.cast<ChatConversation?>().firstWhere(
      (c) => c?.tripId == tripId,
      orElse: () => null,
    );
    if (existing != null) return existing.id;
    try {
      final room = await ref
          .read(chatRepositoryProvider)
          .getTripGroupConversation(tripId);
      if (room == null) return null;
      state = [room, ...state.where((c) => c.id != room.id)];
      return room.id;
    } catch (_) {
      return null;
    }
  }

  /// Mở chat Grunt: lấy thread Grunt của tôi (server tự
  /// tạo nếu chưa có), đưa lên đầu danh sách rồi trả về id để màn hình
  /// điều hướng tới `/chat/:id`. Trả về null khi không tạo được
  /// (mất mạng) — màn hình tự báo lỗi thay vì mở màn trắng.
  Future<String?> startGruntChat() async {
    final existing = state.cast<ChatConversation?>().firstWhere(
      (c) => c?.isAi ?? false,
      orElse: () => null,
    );
    if (existing != null) return existing.id;
    try {
      final thread = await ref
          .read(chatRepositoryProvider)
          .getOrCreateGruntThread();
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
          .sendMessage(
            convId: convId,
            text: trimmed,
            isAi: conv.isAi,
            tripId: conv.tripId,
          );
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
