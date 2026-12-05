import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../application/marketplace_chat_provider.dart';
import '../application/marketplace_provider.dart';
import '../data/marketplace_models.dart';

/// Chat với đối tác (P1-4).
///
/// Backend có GET /marketplace-chat/conversations và POST
/// /conversations/{id}/messages, nhưng KHÔNG có endpoint lấy lịch sử
/// tin nhắn của một hội thoại — màn chi tiết vì vậy chỉ hiển thị các
/// tin nhắn gửi trong phiên này, kèm ghi chú rõ ràng. (Đã tự quyết)
class MarketplaceChatListScreen extends ConsumerWidget {
  const MarketplaceChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(marketplaceProvider);
    // Số tin chưa đọc trong chat đối tác (GET
    // /marketplace-chat/conversations/unread-count, nối ở đợt sửa tổng
    // 05/12/2026). Backend hiện trả 0 — badge chỉ hiện khi > 0.
    final unread = ref.watch(marketplaceChatProvider).unreadCount;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat đối tác'),
        actions: [
          if (unread > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Badge(
                label: Text('$unread'),
                child: const Icon(Icons.mark_email_unread_outlined),
              ),
            ),
        ],
      ),
      body: state.conversations.isEmpty
          ? const Center(
              child: Text(
                'Chưa có hội thoại nào.\nĐặt khách sạn/hoạt động để bắt đầu chat với đối tác.',
                textAlign: TextAlign.center,
              ),
            )
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(marketplaceProvider.notifier).loadConversations(),
              child: ListView.separated(
                itemCount: state.conversations.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final c = state.conversations[i];
                  return ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        (c.partnerName.isNotEmpty ? c.partnerName : '?')[0],
                      ),
                    ),
                    title: Text(c.title.isNotEmpty ? c.title : 'Đối tác'),
                    subtitle: Text(
                      c.lastMessage.isEmpty
                          ? 'Chưa có tin nhắn'
                          : c.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(LucideIcons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MarketplaceChatDetailScreen(conversation: c),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class MarketplaceChatDetailScreen extends ConsumerStatefulWidget {
  const MarketplaceChatDetailScreen({required this.conversation, super.key});

  final PartnerConversation conversation;

  @override
  ConsumerState<MarketplaceChatDetailScreen> createState() =>
      _MarketplaceChatDetailScreenState();
}

class _MarketplaceChatDetailScreenState
    extends ConsumerState<MarketplaceChatDetailScreen> {
  final _ctrl = TextEditingController();
  final _messages = <PartnerMessage>[];
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final msg = await ref
        .read(marketplaceProvider.notifier)
        .sendPartnerMessage(widget.conversation.id, text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (msg == null) {
      showTopAppToast(context, 'Gửi tin nhắn thất bại, thử lại sau.');
      return;
    }
    setState(() {
      _messages.add(msg);
      _ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conversation;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.title.isNotEmpty ? c.title : 'Đối tác'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: AppColors.screenBg(context),
            child: const Text(
              'Lịch sử tin nhắn chưa tải được vì backend chưa có endpoint '
              'lấy tin nhắn của hội thoại — tin nhắn bạn gửi sẽ hiển thị ở đây.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: Text('Chưa có tin nhắn nào.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      return Align(
                        alignment: m.isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: m.isMine
                                ? AppColors.primary
                                : AppColors.cardBg(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            m.text,
                            style: TextStyle(
                              color: m.isMine
                                  ? Colors.white
                                  : AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      decoration: const InputDecoration(
                        hintText: 'Nhắn cho đối tác...',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
