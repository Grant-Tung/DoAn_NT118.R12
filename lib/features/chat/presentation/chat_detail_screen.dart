import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/profile_slug.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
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

  /// Tên người gửi trong bong bóng tin nhắn của người khác.
  ///
  /// Bấm để mở hồ sơ khi tên suy ra được slug người dùng (Kim ->
  /// kimdidau, Matchaa -> matchaa). Trợ lý Grunt và đối tác đặt chỗ
  /// (Meliá Vinpearl Hue) không có hồ sơ nên chỉ hiện chữ thường.
  Widget _senderName(BuildContext context, String senderName) {
    const style = TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 11,
      color: AppColors.primary,
    );
    final slug = profileSlugFromName(senderName);
    if (slug == null) return Text(senderName, style: style);
    return Semantics(
      button: true,
      label: 'Xem hồ sơ của $senderName',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/users/$slug'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(senderName, style: style),
        ),
      ),
    );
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
    // Id lạ KHÔNG được fallback sang hội thoại đầu tiên — màn "Không tìm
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

    // Chỉ hội thoại Tin nhắn 1-1 mới bấm title/avatar để xem hồ sơ;
    // nhóm, đặt chỗ và trợ lý AI không có hồ sơ người dùng.
    final titleSlug = (!conv.isAi && conv.category == 'Tin nhắn')
        ? profileSlugFromName(conv.title)
        : null;
    final titleRow = Row(
      children: [
        if (conv.isAi) ...[
          const GruntMascot(size: 30),
          const SizedBox(width: 8),
        ] else if (titleSlug != null) ...[
          CircleAvatar(
            radius: 15,
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
            child: const Icon(
              LucideIcons.user,
              color: AppColors.primary,
              size: 16,
            ),
          ),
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
    );

    return Scaffold(
      appBar: AppBar(
        title: titleSlug == null
            ? titleRow
            : Semantics(
                button: true,
                label: 'Xem hồ sơ của ${conv.title}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push('/users/$titleSlug'),
                  child: titleRow,
                ),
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
                  alignment: m.isMe
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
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
                        if (!m.isMe) _senderName(context, m.senderName),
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
