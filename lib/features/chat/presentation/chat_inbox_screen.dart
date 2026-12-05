import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/pengoo_mascot.dart';
import '../application/chat_provider.dart';

/// Trò chuyện theo Hình 14.11: tab Tất cả / Chưa đọc / Nhóm / Tin nhắn / Đặt chỗ.
class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  static const _tabs = ['Tất cả', 'Chưa đọc', 'Nhóm', 'Tin nhắn', 'Đặt chỗ'];
  String _selectedTab = 'Tất cả';
  bool _startingPengoo = false;

  /// Mở chat Pengoo (§6.2-11): lấy/tạo thread rồi vào màn hội thoại.
  Future<void> _openPengooChat() async {
    if (_startingPengoo) return;
    setState(() => _startingPengoo = true);
    final id = await ref.read(chatProvider.notifier).startPengooChat();
    if (!mounted) return;
    setState(() => _startingPengoo = false);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được chat Pengoo, thử lại sau')),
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
        'Đặt chỗ' => c.category == 'Đặt chỗ',
        _ => true,
      };
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.onboardingLightBlue, Colors.transparent],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Trò chuyện',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      // §6.2-11: icon tìm kiếm ở đầu màn Trò chuyện.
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
                          selectedColor: AppColors.primary,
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
                padding: const EdgeInsets.symmetric(horizontal: 12),
                // §6.2-11: danh sách rỗng thì 1 item duy nhất là empty
                // state có lối vào chat Pengoo, thay vì màn hình trắng.
                itemCount: filtered.isEmpty ? 1 : filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  if (filtered.isEmpty) {
                    return _buildEmptyState(context, conversations.isEmpty);
                  }
                  final conv = filtered[i];
                  return ListTile(
                    onTap: () {
                      ref.read(chatProvider.notifier).markRead(conv.id);
                      context.push('/chat/${conv.id}');
                    },
                    leading: conv.isAi
                        ? const PengooMascot(size: 44)
                        : CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primary.withValues(
                              alpha: 0.14,
                            ),
                            child: Icon(
                              conv.category == 'Nhóm'
                                  ? LucideIcons.users
                                  : conv.category == 'Đặt chỗ'
                                      ? Icons.hotel_outlined
                                      : LucideIcons.user,
                              color: AppColors.primary,
                              size: 20,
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
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Row(
                      children: [
                        Expanded(
                          child: Text(
                            conv.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textMuted,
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
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Center(child: PengooMascot(size: 116)),
          const SizedBox(height: 16),
          Text(
            noConversations
                ? 'Chưa có cuộc trò chuyện nào'
                : 'Không có hội thoại trong mục này',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            noConversations
                ? 'Chat với Pengoo để được gợi ý quán ăn, lịch trình và điểm đến cho chuyến đi của bạn.'
                : 'Thử chọn tab khác để xem các cuộc trò chuyện còn lại.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          if (noConversations) ...[
            const SizedBox(height: 20),
            Center(
              child: FilledButton.icon(
                onPressed: _startingPengoo ? null : _openPengooChat,
                icon: _startingPengoo
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chat_bubble_outline, size: 18),
                label: Text(_startingPengoo ? 'Đang mở...' : 'Chat với Pengoo'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
