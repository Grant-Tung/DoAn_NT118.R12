import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/profile_slug.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../../moderation/presentation/report_sheet.dart';
import '../application/feed_provider.dart';
import 'post_card.dart';

/// Chi tiết bài đăng.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  /// Mở hồ sơ công khai của người bình luận theo tên hiển thị.
  /// Tác giả bài đăng đã bấm được qua header của [PostCard] ở trên.
  void _openCommenterProfile(String authorName) {
    final slug = profileSlugFromName(authorName);
    if (slug == null || GoRouter.maybeOf(context) == null) return;
    context.push('/users/$slug');
  }

  @override
  Widget build(BuildContext context) {
    final posts = ref.watch(feedProvider).posts;
    final post = posts.cast().firstWhere(
      (p) => p?.id == widget.postId,
      orElse: () => posts.isNotEmpty ? posts.first : null,
    );
    final userName = ref.watch(authProvider).user?.displayName ?? 'Công Tùng';

    if (post == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bài đăng')),
        body: const Center(child: Text('Không tìm thấy bài đăng')),
      );
    }

    // Thanh nav nổi của shell (pill cao 64, cách đáy 16 + safe area)
    // vẽ đè lên màn này vì chi tiết bài viết nằm trong shell. Ô nhập
    // bình luận phải nằm TRÊN pill đó: đáy ô cách đáy màn
    // 16 (lề pill) + 64 (cao pill) + 16 (khoảng hở) + safe area.
    // Khi bàn phím mở, cả shell lẫn màn này cùng co lại theo
    // viewInsets nên khoảng cách tương đối với pill giữ nguyên,
    // ô nhập + nút gửi không bị pill che ở cả hai trạng thái.
    final commentBarBottom = 96 + MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            SingleChildScrollView(
              // Đệm đáy đủ để bình luận cuối cuộn lên trên ô nhập
              // (cao 52) + khoảng hở, không bị ô nhập/nav che.
              padding: EdgeInsets.fromLTRB(16, 8, 16, commentBarBottom + 68),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.arrow_back,
                        onTap: () => context.pop(),
                      ),
                      const Spacer(),
                      // báo cáo bài đăng vi phạm.
                      CircleIconButton(
                        icon: Icons.flag_outlined,
                        onTap: () => showReportSheet(
                          context,
                          ref,
                          targetType: 'post',
                          targetId: post.id,
                          targetLabel: post.title.isEmpty
                              ? post.authorName
                              : post.title,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PostCard(
                    post: post,
                    onTripTap: () => context.push(
                      '/shared-trip/${post.tripId ?? 'trip_hue_2026'}',
                    ),
                    onLike: () =>
                        ref.read(feedProvider.notifier).toggleLike(post.id),
                    onBookmark: () {
                      ref.read(feedProvider.notifier).toggleSave(post.id);
                      showTopAppToast(
                        context,
                        post.isSaved ? 'Đã bỏ lưu' : 'Đã thêm',
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  if (post.comments.isNotEmpty) ...[
                    Text(
                      'Bình luận (${post.comments.length})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...post.comments.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Xem hồ sơ của ${c.authorName}',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    _openCommenterProfile(c.authorName),
                                child: AppAvatar(
                                  imagePath: c.avatar,
                                  name: c.authorName,
                                  color: AppColors.primary,
                                  radius: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.cardBg(context),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Semantics(
                                            button: true,
                                            label:
                                                'Xem hồ sơ của ${c.authorName}',
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () =>
                                                  _openCommenterProfile(
                                                    c.authorName,
                                                  ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 2,
                                                    ),
                                                child: Text(
                                                  c.authorName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                    color:
                                                        AppColors.textPrimary(
                                                          context,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          c.createdAtLabel,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary(
                                              context,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      c.content,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: AppColors.textBody(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: commentBarBottom,
              child: Container(
                height: 52,
                padding: const EdgeInsets.only(left: 8, right: 6),
                decoration: BoxDecoration(
                  color: AppColors.cardBg(context),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: AppColors.isDark(context)
                      ? null
                      : AppColors.cardShadow,
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Row(
                  children: [
                    AppAvatar(
                      imagePath: AppImages.profileCongTung,
                      name: userName,
                      color: AppColors.primary,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _commentCtrl,
                        decoration: InputDecoration(
                          hintText: 'Viết bình luận...',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary(context),
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        if (_commentCtrl.text.trim().isEmpty) return;
                        ref
                            .read(feedProvider.notifier)
                            .addComment(post.id, userName, _commentCtrl.text);
                        _commentCtrl.clear();
                      },
                      icon: const Icon(
                        Icons.send,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
