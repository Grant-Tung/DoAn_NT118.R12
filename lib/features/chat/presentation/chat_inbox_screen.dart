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
                  const Text(
                    'Trò chuyện',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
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
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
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
}
