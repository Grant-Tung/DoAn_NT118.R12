import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/profile_slug.dart';
import '../application/chat_provider.dart';

/// Trò chuyện: tab Tất cả / Chưa đọc / Nhóm / Tin nhắn.
class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  static const _tabs = ['Tất cả', 'Chưa đọc', 'Nhóm', 'Tin nhắn'];
  String _selectedTab = 'Tất cả';
  bool _startingGrunt = false;

  /// Mở chat Grunt: lấy/tạo thread rồi vào màn hội thoại.
  Future<void> _openGruntChat() async {
    if (_startingGrunt) return;
    setState(() => _startingGrunt = true);
    final id = await ref.read(chatProvider.notifier).startGruntChat();
    if (!mounted) return;
    setState(() => _startingGrunt = false);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không mở được chat với Grunt, thử lại sau'),
        ),
      );
      return;
    }
    context.push('/chat/$id');
  }

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(chatProvider);
    final filtered = conversations.where((c) {
      return switch (_selectedTab) {
        'Chưa đọc' => c.unreadCount > 0,
        'Nhóm' => c.category == 'Nhóm',
        'Tin nhắn' => c.category == 'Tin nhắn' || c.isAi,
        _ => true,
      };
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Trò chuyện',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ),
                      // icon tìm kiếm ở đầu màn Trò chuyện.
                      IconButton(
                        icon: const Icon(Icons.search),
                        tooltip: 'Tìm kiếm',
                        onPressed: () => context.push('/search'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _tabs.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final t = _tabs[i];
                        final selected = _selectedTab == t;
                        return ChoiceChip(
                          label: Text(t),
                          selected: selected,
                          selectedColor: AppColors.primaryFilled,
                          checkmarkColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? AppColors.primaryFilled
                                : AppColors.border(context),
                          ),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : null,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _selectedTab = t),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                // Đệm đáy chuẩn shell để hội thoại cuối không bị
                // thanh điều hướng nổi che.
                padding: EdgeInsets.fromLTRB(
                  12,
                  0,
                  12,
                  AppColors.shellBottomPadding +
                      MediaQuery.paddingOf(context).bottom,
                ),
                // danh sách rỗng thì 1 item duy nhất là empty
                // state có lối vào chat Grunt, thay vì màn hình trắng.
                itemCount: filtered.isEmpty ? 1 : filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  if (filtered.isEmpty) {
                    return _buildEmptyState(context, conversations.isEmpty);
                  }
                  final conv = filtered[i];
                  final avatar = CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primaryBrand.withValues(
                      alpha: 0.14,
                    ),
                    child: Icon(
                      conv.isAi
                          ? Icons.smart_toy_outlined
                          : conv.category == 'Nhóm'
                          ? LucideIcons.users
                          : LucideIcons.user,
                      color: AppColors.primaryBrand,
                      size: 20,
                    ),
                  );
                  // Chỉ hội thoại Tin nhắn 1-1 mới có hồ sơ người dùng:
                  // bấm avatar mở hồ sơ, bấm phần còn lại vẫn mở hội
                  // thoại. Nhóm/AI giữ nguyên hành vi cũ.
                  final profileSlugValue =
                      (!conv.isAi && conv.category == 'Tin nhắn')
                      ? profileSlugFromName(conv.title)
                      : null;
                  return ListTile(
                    onTap: () {
                      ref.read(chatProvider.notifier).markRead(conv.id);
                      context.push('/chat/${conv.id}');
                    },
                    leading: profileSlugValue == null
                        ? avatar
                        : Semantics(
                            button: true,
                            label: 'Xem hồ sơ của ${conv.title}',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () =>
                                  context.push('/users/$profileSlugValue'),
                              child: avatar,
                            ),
                          ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            conv.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          conv.timeLabel,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            // Nhóm theo chuyến ghi rõ số thành viên
                            // trước tin nhắn cuối.
                            conv.tripId != null && conv.memberNames.isNotEmpty
                                ? '${conv.memberNames.length} thành viên · '
                                      '${conv.lastMessage}'
                                : conv.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                        if (conv.unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentPink,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${conv.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, bool noConversations) {
    // Column (không phải ListView lồng) vì đây là 1 item trong
    // ListView.separated của inbox.
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryBrand.withValues(alpha: 0.14),
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 26,
                color: AppColors.primaryBrand,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            noConversations
                ? 'Chưa có cuộc trò chuyện nào'
                : 'Không có hội thoại trong mục này',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            noConversations
                ? 'Chat với Grunt để được gợi ý quán ăn, lịch trình và điểm đến cho chuyến đi của bạn.'
                : 'Thử chọn tab khác để xem các cuộc trò chuyện còn lại.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary(context),
            ),
          ),
          if (noConversations) ...[
            const SizedBox(height: 20),
            Center(
              child: FilledButton.icon(
                onPressed: _startingGrunt ? null : _openGruntChat,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryFilled,
                  foregroundColor: Colors.white,
                ),
                icon: _startingGrunt
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chat_bubble_outline, size: 18),
                label: Text(_startingGrunt ? 'Đang mở...' : 'Chat với Grunt'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
