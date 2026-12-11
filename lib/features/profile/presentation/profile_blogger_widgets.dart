import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../data/profile_sample_data.dart';

/// Bố cục trang cá nhân travel blogger dùng chung cho Profile của mình
/// và Profile người khác: ảnh bìa 160px, avatar 84px chồng mép bìa
/// -42px, tên + tích xanh, vị trí, bio 2 dòng, card thống kê 4 cột
/// cao 64px và 4 tab dính đầu trang khi cuộn
/// (NestedScrollView + SliverAppBar ghim tab).

/// Một ô trong card thống kê 4 cột.
class ProfileStat {
  const ProfileStat({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// Khung trang blogger: quản lý tab đang chọn, header cuộn đi và
/// thanh tab dính lại ở đầu trang.
class BloggerProfileView extends StatefulWidget {
  const BloggerProfileView({
    super.key,
    required this.displayName,
    required this.handle,
    required this.avatarPath,
    required this.coverPath,
    required this.locationLine,
    required this.bio,
    required this.isVerified,
    required this.avatarActions,
    required this.statsBuilder,
    required this.tabLabels,
    required this.tabBodies,
    this.coverActions = const [],
    this.showBackButton = false,
    this.onAvatarTap,
    this.headerExtra,
    this.bottomPadding = 24,
    this.floatingBubble,
  });

  final String displayName;

  /// Handle đã gồm '@', vd '@congtung.di'.
  final String handle;
  final String avatarPath;
  final String coverPath;

  /// Dòng vị trí, vd 'Hà Nội · 14 tỉnh đã đi'.
  final String locationLine;
  final String bio;
  final bool isVerified;

  /// Cụm nút cao 36px bên phải avatar (Chỉnh sửa/Chia sẻ hoặc
  /// Theo dõi/Nhắn tin).
  final Widget avatarActions;

  /// Card thống kê; nhận callback chuyển tab (vd chạm Chuyến đi).
  final Widget Function(void Function(int tab) selectTab) statsBuilder;

  final List<String> tabLabels;
  final List<Widget> tabBodies;

  /// Nút nổi trên ảnh bìa góc phải (Ví/Cài đặt ở trang của mình).
  final List<Widget> coverActions;
  final bool showBackButton;
  final VoidCallback? onAvatarTap;

  /// Nội dung thêm dưới card thống kê (vd nút Viết bài).
  final Widget? headerExtra;

  /// Đệm đáy nội dung tab (trang trong Shell: 104 + inset hệ thống).
  final double bottomPadding;

  /// Bong bóng nổi góc dưới phải (chat Grunt ở trang của mình).
  final Widget? floatingBubble;

  @override
  State<BloggerProfileView> createState() => _BloggerProfileViewState();
}

class _BloggerProfileViewState extends State<BloggerProfileView> {
  int _tab = 0;

  void _selectTab(int tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.screenBg(context);
    return Stack(
      children: [
        NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(child: _buildHeader(context)),
            // Thanh tab dính đầu trang khi cuộn qua header.
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              toolbarHeight: 54,
              titleSpacing: 0,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: bg,
              surfaceTintColor: Colors.transparent,
              title: _buildTabBar(context),
            ),
          ],
          body: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: widget.bottomPadding),
            child: widget.tabBodies[_tab],
          ),
        ),
        if (widget.floatingBubble != null)
          Positioned(
            right: 16,
            bottom: AppColors.shellBottomPadding + 8,
            child: widget.floatingBubble!,
          ),
      ],
    );
  }

  Widget _buildTabBar(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < widget.tabLabels.length; i++)
            Padding(
              padding: EdgeInsets.only(
                right: i == widget.tabLabels.length - 1 ? 0 : 8,
              ),
              child: ChoiceChip(
                label: Text(widget.tabLabels[i]),
                selected: _tab == i,
                onSelected: (_) => _selectTab(i),
                showCheckmark: false,
                selectedColor: AppColors.primaryFilled,
                backgroundColor: AppColors.cardBg(context),
                side: BorderSide(color: AppColors.border(context)),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelStyle: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _tab == i
                      ? Colors.white
                      : AppColors.textPrimary(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Ảnh bìa 160px + avatar 84px chồng mép bìa -42px.
        SizedBox(
          height: 202,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 160,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(
                      path: widget.coverPath.isEmpty
                          ? AppImages.halong
                          : widget.coverPath,
                      width: double.infinity,
                      height: 160,
                    ),
                    // Gradient tối nhẹ ~30% ở cạnh trên cho nút nổi rõ.
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [Color(0x4D000000), Colors.transparent],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showBackButton)
                Positioned(
                  left: 16,
                  top: topInset + 10,
                  child: _CoverCircleButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Quay lại',
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                  ),
                ),
              if (widget.coverActions.isNotEmpty)
                Positioned(
                  right: 16,
                  top: topInset + 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < widget.coverActions.length; i++)
                        Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 10),
                          child: widget.coverActions[i],
                        ),
                    ],
                  ),
                ),
              Positioned(
                left: 16,
                top: 118, // 160 - 42: avatar chồng mép bìa -42px
                child: GestureDetector(
                  onTap: widget.onAvatarTap,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: AppColors.isDark(context)
                              ? null
                              : AppColors.cardShadow,
                        ),
                        child: ClipOval(
                          child: AppImage(
                            path: widget.avatarPath.isEmpty
                                ? AppImages.fallbackPhoto
                                : widget.avatarPath,
                            width: 84,
                            height: 84,
                          ),
                        ),
                      ),
                      if (widget.onAvatarTap != null)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: AppColors.cardBg(context),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.screenBg(context),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 15,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(right: 16, bottom: 0, child: widget.avatarActions),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      widget.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  if (widget.isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified,
                      size: 16,
                      color: AppColors.primaryBrand,
                    ),
                  ],
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '· ${widget.handle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 15,
                    color: AppColors.textSecondary(context),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.locationLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.bio,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.textBody(context),
                ),
              ),
              const SizedBox(height: 14),
              widget.statsBuilder(_selectTab),
              if (widget.headerExtra != null) ...[
                const SizedBox(height: 14),
                widget.headerExtra!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Nút tròn nổi trên ảnh bìa (back / ví / cài đặt).
class ProfileCoverButton extends StatelessWidget {
  const ProfileCoverButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) =>
      _CoverCircleButton(icon: icon, onTap: onTap, tooltip: tooltip);
}

class _CoverCircleButton extends StatelessWidget {
  const _CoverCircleButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: AppColors.cardBg(context),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: AppColors.textPrimary(context)),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Nút gọn cao 36px cạnh avatar.
class ProfileActionButton extends StatelessWidget {
  const ProfileActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// true = nền primaryFilled chữ trắng; false = viền, nền card.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : AppColors.textPrimary(context);
    return Material(
      color: filled ? AppColors.primaryFilled : AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(AppColors.chipRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppColors.chipRadius),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppColors.chipRadius),
            border: filled
                ? null
                : Border.all(color: AppColors.border(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 17, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút icon tròn gọn cao 36px cạnh avatar (vd Chia sẻ).
class ProfileActionIconButton extends StatelessWidget {
  const ProfileActionIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: AppColors.cardBg(context),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Icon(icon, size: 18, color: AppColors.textPrimary(context)),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Card thống kê 4 cột cao 64px.
class ProfileStatsCard extends StatelessWidget {
  const ProfileStatsCard({super.key, required this.stats});

  final List<ProfileStat> stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Row(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Container(width: 1, height: 36, color: AppColors.border(context)),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
                onTap: stats[i].onTap,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      stats[i].value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stats[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lưới Bài viết 3 cột tỉ lệ 4:5, khoảng hở 2px, badge khi nhiều ảnh.
class ProfilePhotoGrid extends StatelessWidget {
  const ProfilePhotoGrid({super.key, required this.tiles, this.authorName});

  final List<ProfilePhotoTile> tiles;
  final String? authorName;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
        childAspectRatio: 4 / 5,
      ),
      itemCount: tiles.length,
      itemBuilder: (context, i) {
        final tile = tiles[i];
        return GestureDetector(
          onTap: () {
            if (tile.postId != null) {
              context.push('/home/post/${tile.postId}');
            } else {
              openPhotoViewer(
                context,
                PhotoViewerArgs(
                  images: tile.images.isEmpty
                      ? [AppImages.fallbackPhoto]
                      : tile.images,
                  title: authorName,
                  subtitle: tile.title,
                  placeName: tile.subtitle.isEmpty ? null : tile.subtitle,
                  placeId: tile.placeId,
                  placeThumb: tile.cover,
                ),
              );
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(path: tile.cover, width: double.infinity),
              if (tile.images.length > 1)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.collections_outlined,
                          size: 12,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${tile.images.length}+',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Thẻ chuyến đi dọc: ảnh bìa, tên, ngày/số ngày, tổng chi.
class ProfileTripCard extends StatelessWidget {
  const ProfileTripCard({super.key, required this.trip});

  final ProfileTripEntry trip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(AppColors.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        onTap: () => context.push(trip.route),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppColors.cardRadius),
            border: Border.all(color: AppColors.border(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppImage(
                path: trip.coverImage.isEmpty
                    ? AppImages.fallbackPhoto
                    : trip.coverImage,
                width: double.infinity,
                height: 132,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            trip.metaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoftBg(context),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Tổng chi ${trip.totalLabel}',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: AppColors.isDark(context)
                                  ? AppColors.primaryBrand
                                  : AppColors.info,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hàng mục đã lưu (địa điểm/quán ăn).
class ProfileSavedTile extends StatelessWidget {
  const ProfileSavedTile({super.key, required this.entry});

  final ProfileSavedEntry entry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(AppColors.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        onTap: () => context.push(entry.route),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppColors.cardRadius),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Row(
            children: [
              AppImage(
                path: entry.image,
                width: 56,
                height: 56,
                borderRadius: AppColors.imageRadius,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.rating != null) ...[
                const Icon(Icons.star, size: 16, color: AppColors.starAmber),
                const SizedBox(width: 3),
                Text(
                  entry.rating!.toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Icon(
                Icons.chevron_right,
                color: AppColors.textSecondary(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ đánh giá đã viết.
class ProfileReviewCard extends StatelessWidget {
  const ProfileReviewCard({super.key, required this.review});

  final ProfileReviewEntry review;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg(context),
      borderRadius: BorderRadius.circular(AppColors.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        onTap: () => context.push(review.route),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppColors.cardRadius),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      review.placeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    review.timeLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Icon(
                      i < review.stars ? Icons.star : Icons.star_border,
                      size: 16,
                      color: AppColors.starAmber,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      review.content,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: AppColors.textBody(context),
                      ),
                    ),
                  ),
                  if (review.image.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    AppImage(
                      path: review.image,
                      width: 64,
                      height: 64,
                      borderRadius: AppColors.imageRadius,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chip lọc nhóm trong tab Đã lưu (Địa điểm / Quán ăn).
class ProfileGroupChip extends StatelessWidget {
  const ProfileGroupChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primaryFilled,
      backgroundColor: AppColors.cardBg(context),
      side: BorderSide(color: AppColors.border(context)),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : AppColors.textPrimary(context),
      ),
    );
  }
}
