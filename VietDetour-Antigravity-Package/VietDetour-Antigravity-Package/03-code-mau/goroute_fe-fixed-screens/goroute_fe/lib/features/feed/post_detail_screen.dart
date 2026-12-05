import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/mock/mock_data.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/post_card.dart';
import '../../shared/widgets/segmented_toggle.dart';

/// Post detail — phone_02.
///
/// No AppBar: safe-area + a back-button row on top, then the full
/// lantern-festival post (alexanartist, MockData.feedPosts[1]) with its
/// single large photo, followed by the Maya post (feedPosts[2]).
/// A floating comment pill is pinned at the bottom, above the shell's
/// floating bottom nav.
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBlue,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button row (no AppBar — content starts at the top
                  // in phone_02).
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(height: 12),
                  PostCard(post: MockData.feedPosts[1]),
                  const SizedBox(height: 28),
                  PostCard(post: MockData.feedPosts[2]),
                ],
              ),
            ),
            // Pinned comment input pill, floating above the bottom nav.
            Positioned(
              left: 16,
              right: 16,
              bottom: 92,
              child: _CommentBar(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating white pill: user avatar + "Viết bình luận..." + send icon.
class _CommentBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.only(left: 6, right: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          AuthorAvatar(
            name: MockData.myName,
            color: AppColors.primary,
            size: 36,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Viết bình luận...',
                hintStyle: TextStyle(fontSize: 14, color: AppColors.grey),
                border: InputBorder.none,
                isDense: true,
              ),
              style: TextStyle(fontSize: 14, color: AppColors.ink),
            ),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.send, size: 20, color: AppColors.primary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
