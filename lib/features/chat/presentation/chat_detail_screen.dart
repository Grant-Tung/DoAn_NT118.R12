import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../application/chat_provider.dart';
import '../data/chat_models.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  const ChatDetailScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _send() {
    if (_ctrl.text.trim().isEmpty) return;
    ref
        .read(chatProvider.notifier)
        .sendMessage(widget.conversationId, _ctrl.text);
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final convs = ref.watch(chatProvider);
    // Hướng 3: id lạ KHÔNG được fallback sang hội thoại đầu tiên (cùng
    // lỗi đã sửa ở TripDetailScreen, BAO-CAO-TEST-2 §6) — màn "Không tìm
    // thấy hội thoại" dưới đây trước đây là code chết khi danh sách
    // không rỗng.
    final conv = convs.cast<ChatConversation?>().firstWhere(
      (c) => c?.id == widget.conversationId,
      orElse: () => null,
    );

    if (conv == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hội thoại')),
        body: const Center(child: Text('Không tìm thấy hội thoại')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (conv.isAi) ...[
              const PengooMascot(size: 30),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                conv.title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (conv.isAi)
            SizedBox(
              height: 40,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                children: [
                  ActionChip(
                    label: const Text('Gợi ý quán ăn ở Huế'),
                    onPressed: () {
                      _ctrl.text = 'Gợi ý quán ăn ở Huế';
                      _send();
                    },
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Thời tiết hôm nay?'),
                    onPressed: () {
                      _ctrl.text = 'Thời tiết hôm nay thế nào?';
                      _send();
                    },
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: conv.messages.length,
              itemBuilder: (context, i) {
                final m = conv.messages[i];
                return Align(
                  alignment:
                      m.isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 290),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: m.isMe
                          ? AppColors.primary
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: m.isMe
                          ? null
                          : Border.all(color: AppColors.lightBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!m.isMe)
                          Text(
                            m.senderName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: AppColors.primary,
                            ),
                          ),
                        Text(
                          m.text,
                          style: TextStyle(
                            color: m.isMe ? Colors.white : null,
                            height: 1.35,
                          ),
                        ),
                        if (m.proposalTitle != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.onboardingLightBlue,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.proposalTitle!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.darkBackground,
                                    fontSize: 13,
                                  ),
                                ),
                                if (m.proposalSubtitle != null)
                                  Text(
                                    m.proposalSubtitle!,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                FilledButton(
                                  onPressed: () => showTopAppToast(
                                    context,
                                    'Đã áp dụng đề xuất vào lịch trình',
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accentPink,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: const Text('Áp dụng'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nhập tin nhắn...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    icon: const Icon(LucideIcons.send, size: 18),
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
