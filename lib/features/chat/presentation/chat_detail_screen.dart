import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/profile_slug.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/grunt_mascot.dart';
import '../../assistant/data/assistant_repository.dart';
import '../../trip_detail/presentation/add_to_trip_sheet.dart';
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
  final _scrollCtrl = ScrollController();

  // --- Chat trợ lý Grunt (chỉ dùng khi hội thoại isAi) ---
  // Lượt hỏi/đáp với Grunt giữ tại màn hình này: câu trả lời lấy từ
  // AssistantRepository.askGrunt (bộ local là đường chính, API AI
  // thật chỉ khi đủ cấu hình --dart-define), kèm thẻ gợi ý bấm được.
  final _gruntTurns = <_GruntTurn>[];
  int _gruntPending = 0;
  String? _gruntCity;
  Timer? _pollTimer;

  /// Đề xuất đã thêm vào chuyến đi trong phiên này (theo id tin nhắn):
  /// nút đổi thành "Đã thêm" và khóa lại, tránh thêm trùng.
  final _appliedProposals = <String>{};
  int _lastMessageCount = -1;

  @override
  void initState() {
    super.initState();
    // Polling nhẹ 5 giây: tin nhắn mới của người khác tự hiện,
    // không cần realtime. Hủy timer khi rời màn.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) ref.read(chatProvider.notifier).load();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _ctrl.dispose();
    _scrollCtrl.dispose();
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
      color: AppColors.primaryFilled,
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
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    // Hội thoại Grunt đi qua bộ phản hồi trợ lý (local/API tùy chọn);
    // các hội thoại còn lại giữ nguyên luồng chat thường.
    final conv = ref
        .read(chatProvider)
        .cast<ChatConversation?>()
        .firstWhere((c) => c?.id == widget.conversationId, orElse: () => null);
    if (conv?.isAi ?? false) {
      _sendToGrunt(text);
      return;
    }
    ref.read(chatProvider.notifier).sendMessage(widget.conversationId, text);
    // Tin mới nằm cuối danh sách (nhóm chuyến có sẵn nhiều tin mẫu):
    // cuộn xuống để thấy ngay tin vừa gửi sau khi lưu local xong.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _scrollToBottom();
    });
  }

  void _sendQuickQuestion(String question) {
    _ctrl.clear();
    _sendToGrunt(question);
  }

  Future<void> _sendToGrunt(String question) async {
    setState(() {
      _gruntTurns.add(_GruntTurn.user(question));
      _gruntPending++;
    });
    _scrollToBottom();
    // Hiệu ứng "đang gõ" tối thiểu ~700ms kể cả khi bộ local trả lời
    // ngay; API thật chậm hơn thì chờ tới khi có câu trả lời.
    final results = await Future.wait<Object?>([
      ref
          .read(assistantRepositoryProvider)
          .askGrunt(question, contextCity: _gruntCity),
      Future<void>.delayed(const Duration(milliseconds: 700)),
    ]);
    if (!mounted) return;
    final reply = results.first as GruntReply;
    setState(() {
      _gruntPending--;
      _gruntCity = reply.city ?? _gruntCity;
      _gruntTurns.add(_GruntTurn.reply(reply));
    });
    _scrollToBottom();
  }

  /// Thêm đề xuất vào một chuyến đi thật qua sheet chọn chuyến/ngày
  /// có sẵn (cùng luồng nút cộng ở màn chuyến chia sẻ).
  Future<void> _applyProposal(ChatMessage m) async {
    final title = (m.proposalTitle ?? '')
        .replaceFirst(RegExp(r'^Đề xuất:\s*'), '')
        .trim();
    if (title.isEmpty) return;
    final lower = title.toLowerCase();
    final added = await showAddToTripSheet(
      context,
      ref,
      title: title,
      category:
          (lower.contains('cơm') ||
              lower.contains('quán') ||
              lower.contains('ăn'))
          ? 'Nhà hàng'
          : 'Tham quan',
    );
    if (!mounted || !added) return;
    setState(() => _appliedProposals.add(m.id));
    showTopAppToast(context, 'Đã thêm "$title" vào lịch trình');
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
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

    // Tin mới về qua polling: đang ở gần cuối thì cuộn theo,
    // đang đọc tin cũ phía trên thì giữ nguyên vị trí.
    if (_lastMessageCount >= 0 &&
        conv.messages.length > _lastMessageCount &&
        _scrollCtrl.hasClients &&
        _scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset < 160) {
      _scrollToBottom();
    }
    _lastMessageCount = conv.messages.length;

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
            backgroundColor: AppColors.primaryBrand.withValues(alpha: 0.14),
            child: const Icon(
              LucideIcons.user,
              color: AppColors.primaryBrand,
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
          // Nhóm chat theo chuyến: hàng thành viên của chuyến ngay dưới
          // tiêu đề, cuộn ngang khi nhóm đông.
          if (conv.tripId != null && conv.memberNames.isNotEmpty)
            SizedBox(
              height: 46,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                children: [
                  Chip(
                    avatar: const Icon(LucideIcons.users, size: 16),
                    label: Text('${conv.memberNames.length} thành viên'),
                    visualDensity: VisualDensity.compact,
                  ),
                  for (final name in conv.memberNames) ...[
                    const SizedBox(width: 8),
                    Chip(
                      avatar: CircleAvatar(
                        backgroundColor: AppColors.primaryBrand.withValues(
                          alpha: 0.14,
                        ),
                        child: Text(
                          name.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryFilled,
                          ),
                        ),
                      ),
                      label: Text(name),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
            ),
          if (conv.isAi)
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: gruntQuickQuestions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final question = gruntQuickQuestions[i];
                  return ActionChip(
                    key: ValueKey('grunt-chip-$i'),
                    label: Text(question),
                    onPressed: () => _sendQuickQuestion(question),
                  );
                },
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(14),
              itemCount:
                  conv.messages.length +
                  (conv.isAi
                      ? _gruntTurns.length + (_gruntPending > 0 ? 1 : 0)
                      : 0),
              itemBuilder: (context, i) {
                // Sau tin nhắn gốc của hội thoại Grunt là các lượt
                // hỏi/đáp trong phiên này và bong bóng "đang gõ".
                if (conv.isAi && i >= conv.messages.length) {
                  final gruntIndex = i - conv.messages.length;
                  if (gruntIndex >= _gruntTurns.length) {
                    return const _GruntTypingBubble();
                  }
                  return _GruntTurnBubble(turn: _gruntTurns[gruntIndex]);
                }
                final m = conv.messages[i];
                return Align(
                  alignment: m.isMe
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                    ),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: m.isMe
                          ? AppColors.primaryFilled
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(16),
                      border: m.isMe
                          ? null
                          : Border.all(color: AppColors.border(context)),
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
                        // Nhóm chuyến hiện giờ gửi: tin mẫu có giờ cố
                        // định, tin mình vừa gửi ghi "Vừa xong".
                        if (conv.tripId != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              m.isMe
                                  ? '${m.senderName} · ${m.timeLabel}'
                                  : m.timeLabel,
                              style: TextStyle(
                                fontSize: 10,
                                color: m.isMe
                                    ? Colors.white70
                                    : AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        if (m.proposalTitle != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.isDark(context)
                                  ? AppColors.primarySoftDark
                                  : AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.proposalTitle!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary(context),
                                    fontSize: 13,
                                  ),
                                ),
                                if (m.proposalSubtitle != null)
                                  Text(
                                    m.proposalSubtitle!,
                                    style: TextStyle(
                                      color: AppColors.textSecondary(context),
                                      fontSize: 11,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                FilledButton.icon(
                                  onPressed: _appliedProposals.contains(m.id)
                                      ? null
                                      : () => _applyProposal(m),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primaryFilled,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: Icon(
                                    _appliedProposals.contains(m.id)
                                        ? Icons.check
                                        : Icons.add,
                                    size: 16,
                                  ),
                                  label: Text(
                                    _appliedProposals.contains(m.id)
                                        ? 'Đã thêm'
                                        : 'Thêm vào chuyến đi',
                                  ),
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
                      decoration: InputDecoration(
                        hintText: conv.tripId != null
                            ? 'Nhắn cho cả nhóm...'
                            : conv.isAi
                            ? 'Hỏi Grunt...'
                            : 'Nhập tin nhắn...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    tooltip: 'Gửi',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryFilled,
                      foregroundColor: Colors.white,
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

/// Một lượt trong phiên chat Grunt: câu hỏi của người dùng hoặc câu
/// trả lời của Grunt kèm thẻ gợi ý.
class _GruntTurn {
  const _GruntTurn.user(this.question) : reply = null;
  const _GruntTurn.reply(this.reply) : question = null;

  final String? question;
  final GruntReply? reply;

  bool get isMe => question != null;
}

class _GruntTurnBubble extends StatelessWidget {
  const _GruntTurnBubble({required this.turn});

  final _GruntTurn turn;

  @override
  Widget build(BuildContext context) {
    final reply = turn.reply;
    return Align(
      alignment: turn.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: turn.isMe
              ? AppColors.primaryFilled
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: turn.isMe
              ? null
              : Border.all(color: AppColors.border(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!turn.isMe)
              const Text(
                'Grunt',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: AppColors.primaryFilled,
                ),
              ),
            Text(
              turn.question ?? reply?.text ?? '',
              style: TextStyle(
                color: turn.isMe ? Colors.white : null,
                height: 1.35,
              ),
            ),
            if (reply != null && reply.suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final suggestion in reply.suggestions)
                _GruntSuggestionCard(suggestion: suggestion),
            ],
          ],
        ),
      ),
    );
  }
}

/// Thẻ địa điểm/quán Grunt gợi ý — bấm mở `/place/:id` hoặc `/food/:id`.
class _GruntSuggestionCard extends StatelessWidget {
  const _GruntSuggestionCard({required this.suggestion});

  final GruntSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final isFood = suggestion.kind == GruntSuggestionKind.food;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppColors.isDark(context)
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('grunt-suggestion-${suggestion.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push(suggestion.route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  isFood ? Icons.restaurant : Icons.place,
                  size: 18,
                  color: AppColors.primaryFilled,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        suggestion.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        suggestion.subtitle,
                        style: TextStyle(
                          color: AppColors.textSecondary(context),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textSecondary(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bong bóng "Grunt đang gõ" hiện ~700ms trước câu trả lời.
class _GruntTypingBubble extends StatelessWidget {
  const _GruntTypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.smart_toy_outlined,
              size: 18,
              color: AppColors.primaryBrand,
            ),
            const SizedBox(width: 8),
            Text(
              'Grunt đang gõ…',
              style: TextStyle(
                color: AppColors.textSecondary(context),
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
