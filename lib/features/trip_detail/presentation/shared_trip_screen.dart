import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_images.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../auth/application/auth_provider.dart';
import '../../feed/data/moments_repository.dart';
import '../../moderation/presentation/report_sheet.dart';
import '../application/trip_provider.dart';
import '../data/trip_models.dart';
import 'add_to_trip_sheet.dart';
import 'stop_photo.dart';

/// Trip ĐƯỢC CHIA SẺ — KHÔNG có tab nào, trang cuộn dọc.
/// Tách riêng khỏi TripDetailScreen của chính mình.
///
/// DỮ LIỆU THẬT: màn hình tải trip công khai theo id qua
/// `GET /v1/api/public/trips/{id}` (backend trả chi tiết đầy đủ gồm
/// destinations + members + stats). Trước đây màn này hardcode toàn bộ
/// trip Huế (tiêu đề, 27 điểm, 19 tim...) nên mở trip công khai khác chỉ
/// hiện toast — nay mọi trip đều mở được, sai id thì báo không tìm thấy.
class SharedTripDetailScreen extends ConsumerStatefulWidget {
  const SharedTripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<SharedTripDetailScreen> createState() =>
      _SharedTripDetailScreenState();
}

/// Icon cho 1 nhóm điểm đến (dựa theo tên category server trả).
IconData _categoryIcon(String category) {
  final c = category.toLowerCase();
  if (c.contains('nhà hàng') || c.contains('ăn') || c.contains('quán')) {
    return Icons.restaurant;
  }
  if (c.contains('khách sạn') || c.contains('lưu trú') || c.contains('nghỉ')) {
    return Icons.bed;
  }
  if (c.contains('di chuyển') || c.contains('phương tiện')) {
    return Icons.directions_bus;
  }
  if (c.contains('mua sắm') || c.contains('chợ')) {
    return Icons.shopping_bag;
  }
  if (c.contains('tâm linh') || c.contains('chùa') || c.contains('đền')) {
    return Icons.temple_buddhist;
  }
  if (c.contains('thiên nhiên') || c.contains('biển')) {
    return Icons.park;
  }
  return Icons.account_balance;
}

/// Màu cho 1 nhóm chi phí (khớp bảng phân bổ ở màn chi tiết trip).
Color _expenseColor(String category) {
  switch (category) {
    case 'Ăn uống':
      return AppColors.catFood;
    case 'Di chuyển':
      return AppColors.catTransport;
    case 'Hoạt động':
      return AppColors.catActivity;
    default:
      return AppColors.catOther;
  }
}

/// Thứ trong tuần tiếng Việt ngắn (T2..CN).
String _vnWeekday(DateTime d) {
  const labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  return labels[(d.weekday - 1).clamp(0, 6)];
}

String _ddMm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

class _SharedTripDetailScreenState
    extends ConsumerState<SharedTripDetailScreen> {
  final _scrollCtrl = ScrollController();
  final _commentCtrl = TextEditingController();
  bool _collapsed = false;
  int _mode = 0; // 0 = Câu chuyện, 1 = Lịch trình gọn
  bool _following = false;
  bool _cloning = false;
  // Các điểm đã thêm vào trip của mình ở chế độ Lịch trình gọn
  // ('ngày:id') — nút ⊕ của điểm đó biến mất sau khi thêm, khớp ảnh
  // thật (điểm đầu tiên trong ảnh cũng không còn ⊕).
  final _addedStops = <String>{};

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final c = _scrollCtrl.offset > 200;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  /// Ảnh bìa: ảnh server (nối base URL khi là đường dẫn tương đối) rồi
  /// tới ảnh gallery, cuối cùng là ảnh theo tên điểm đến.
  String _coverFor(Trip trip) {
    var cover = trip.coverImage;
    if (cover.startsWith('/') && EnvConfig.apiBaseUrl.isNotEmpty) {
      cover = '${EnvConfig.apiBaseUrl}$cover';
    }
    if (cover.isNotEmpty) return cover;
    if (trip.galleryImages.isNotEmpty) return trip.galleryImages.first;
    final firstDest = trip.destinations.isNotEmpty
        ? trip.destinations.first
        : trip.title;
    return photoForStop(firstDest, 0);
  }

  /// "Mỗi người": theo tổng chi thực tế chia cho số thành viên; chưa có
  /// chi phí thì chia theo ngân sách; không có số liệu thì '—'.
  String _perPersonLabel(Trip trip) {
    if (trip.totalExpenseVnd > 0) return formatVndExact(trip.perPersonVnd);
    if (trip.budgetLimitVnd > 0 && trip.members.isNotEmpty) {
      return formatVndExact(
        (trip.budgetLimitVnd / trip.members.length).round(),
      );
    }
    return '—';
  }

  /// Ngày của 1 ngày trong lịch trình (ngày bắt đầu + offset).
  DateTime? _dayDate(Trip trip, int dayIndex) {
    final start = trip.startDate;
    if (start == null) return null;
    return start.add(Duration(days: dayIndex - 1));
  }

  Map<int, List<TripActivity>> _groupByDay(Trip trip) {
    final days = <int, List<TripActivity>>{};
    for (final a in trip.activities) {
      (days[a.dayIndex] ??= []).add(a);
    }
    for (final list in days.values) {
      list.sort((a, b) => a.time.compareTo(b.time));
    }
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(publicTripProvider(widget.tripId));
    // skipLoadingOnReload: khi tổng chi được làm mới (thêm chi tiêu,
    // clone) màn giữ nguyên nội dung + vị trí cuộn, không nháy spinner.
    return tripAsync.when(
      skipLoadingOnReload: true,
      loading: () => Scaffold(
        backgroundColor: AppColors.screenBg(context),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => _buildMessageScreen(
        context,
        title: 'Không tải được chuyến đi',
        message: 'Kiểm tra kết nối mạng rồi thử lại.',
        onRetry: () => ref.invalidate(publicTripProvider(widget.tripId)),
      ),
      data: (trip) {
        if (trip == null) {
          return _buildMessageScreen(
            context,
            title: 'Không tìm thấy chuyến đi',
            message:
                'Chuyến đi này không tồn tại hoặc không còn công khai.',
            onRetry: null,
          );
        }
        return _buildTripView(context, trip);
      },
    );
  }

  /// Màn thông báo (lỗi / không tìm thấy) có nút quay lại + thử lại.
  Widget _buildMessageScreen(
    BuildContext context, {
    required String title,
    required String message,
    required VoidCallback? onRetry,
  }) {
    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      appBar: AppBar(
        backgroundColor: AppColors.surfaceBg(context),
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: AppColors.textPrimary(context),
          ),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.route_outlined,
                size: 56,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 20),
              if (onRetry != null)
                FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: const Text('Thử lại'),
                ),
              if (onRetry != null) const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Về trang chủ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTripView(BuildContext context, Trip trip) {
    final userName =
        ref.watch(authProvider).user?.displayName ?? 'Công Tùng';
    final days = _groupByDay(trip);
    final dayIndexes = days.keys.toList()..sort();
    // Thanh bình luận nổi: cao 54, cách đáy màn 16 + safe area (thanh
    // cử chỉ). Đệm đáy vùng cuộn tính đúng theo 3 số này để mục cuối
    // cuộn lên trọn trên thanh bình luận, không bị che.
    const commentBarHeight = 54.0;
    final commentBarBottom = 16 + MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.screenBg(context),
      body: Stack(
        children: [
          CustomScrollView(
            controller: _scrollCtrl,
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: AppColors.surfaceBg(context),
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: CircleIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => context.pop(),
                  ),
                ),
                actions: [
                  CircleIconButton(
                    icon: Icons.share_outlined,
                    // Trước đây chỉ toast "Đã sao chép liên kết" mà
                    // không sao chép gì — nay sao chép link thật.
                    onTap: () {
                      Clipboard.setData(
                        ClipboardData(text: _shareLink),
                      );
                      showTopAppToast(context, 'Đã sao chép liên kết');
                    },
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(
                    icon: Icons.more_horiz,
                    onTap: () => _openMoreSheet(context, trip),
                  ),
                  const SizedBox(width: 12),
                ],
                title: _collapsed
                    ? Text(
                        trip.title,
                        style: TextStyle(
                          color: AppColors.textPrimary(context),
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      )
                    : null,
                flexibleSpace: FlexibleSpaceBar(
                  background: AppImage(path: _coverFor(trip)),
                ),
              ),
              // Thẻ thông tin chồng lên ảnh bìa 16px. Ảnh bìa vẽ đè
              // lên dải 16px trên cùng của thẻ nên đệm trên trong thẻ
              // phải lớn hơn 16 (xem _buildTicketCard) để nhãn vị trí
              // không bị ảnh cắt mất nửa trên.
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -16),
                  child: _buildTicketCard(context, trip),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  // Transform không đổi layout: khoảng trống thật dưới
                  // thẻ = 16 (dịch lên) + 4 = 20px như mong muốn.
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _buildActionButtons(context, trip),
                ),
              ),
              if (trip.activities.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _buildStopsHeader(context, trip),
                  ),
                ),
                // Bảng phân bổ ngân sách chỉ hiện ở chế độ Câu chuyện
                // và chỉ khi có số liệu tiền.
                if (_mode == 0 &&
                    (trip.totalExpenseVnd > 0 ||
                        trip.budgetLimitVnd > 0))
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                      child: _buildBudgetCard(context, trip),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: SegmentedToggle(
                      options: const ['Câu chuyện', 'Lịch trình gọn'],
                      selectedIndex: _mode,
                      onSelected: (i) => setState(() => _mode = i),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: _mode == 0
                        ? _buildStoryView(context, trip, days, dayIndexes)
                        : _buildCompactView(context, trip, days, dayIndexes),
                  ),
                ),
              ] else
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: Text(
                      'Chuyến đi này chưa có điểm đến nào.',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              // Đệm đáy = chiều cao thanh bình luận + khoảng cách đáy
              // của nó (gồm safe area) + 24 thở: cuộn hết cỡ thì nội
              // dung cuối nằm trọn trên thanh bình luận.
              SliverToBoxAdapter(
                child: SizedBox(
                  height: commentBarHeight + commentBarBottom + 24,
                ),
              ),
            ],
          ),
          // Ô bình luận ghim ở dưới.
          Positioned(
            left: 16,
            right: 16,
            bottom: commentBarBottom,
            child: Container(
              height: commentBarHeight,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(27),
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
                    radius: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _commentCtrl,
                      decoration: InputDecoration(
                        hintText: 'Viết bình luận...',
                        hintStyle: TextStyle(
                          color: AppColors.textSecondary(context),
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      if (_commentCtrl.text.trim().isEmpty) return;
                      _commentCtrl.clear();
                      // Server chưa có endpoint bình luận cho trip nên
                      // không giả vờ đã gửi thành công.
                      showTopAppToast(
                        context,
                        'Bình luận cho chuyến đi chưa khả dụng trong bản này',
                      );
                    },
                    icon: Icon(
                      Icons.send,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(BuildContext context, Trip trip) {
    final owner = trip.members.isNotEmpty
        ? trip.members.firstWhere(
            (m) => m.role == 'owner',
            orElse: () => trip.members.first,
          )
        : null;
    final destLabel = trip.destinations.isNotEmpty
        ? trip.destinations.first.toUpperCase()
        : 'CHUYẾN ĐI';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      // Đệm trên 26 > 16px chồng lấn với ảnh bìa: nhãn vị trí nằm
      // trọn dưới mép ảnh, cách mép ảnh 10px.
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 16,
                color: AppColors.textSecondary(context),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  destLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            trip.title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            trip.dateRangeLabel,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatCell(label: 'NGÀY', value: '${trip.dayCount}'),
              _StatCell(label: 'ĐIỂM', value: '${trip.activities.length}'),
              _StatCell(
                label: 'NGƯỜI',
                value: '${trip.members.length}',
              ),
              // Cột tiền rộng gấp đôi: '822.342đ' không bị rớt chữ
              // 'đ' xuống dòng hai ở màn hẹp.
              _StatCell(
                label: 'MỖI NGƯỜI',
                value: _perPersonLabel(trip),
                flex: 2,
              ),
            ],
          ),
          if (owner != null) ...[
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final count = (constraints.maxWidth / 10).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    count,
                    (_) => Container(
                      width: 5,
                      height: 1,
                      color: AppColors.border(context),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                AppAvatar(
                  imagePath: owner.avatar.isNotEmpty ? owner.avatar : null,
                  name: owner.name,
                  color: AppColors.primary,
                  radius: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        owner.name,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      Text(
                        trip.members.length > 1
                            ? 'cùng ${trip.members.length - 1} người'
                            : 'Chủ chuyến đi',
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
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _toggleFollow(owner.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _following
                          ? AppColors.primary
                          : AppColors.surfaceBg(context),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Text(
                      _following ? 'Đang theo dõi' : 'Theo dõi',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _following
                            ? Colors.white
                            : AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _toggleFollow(String userId) async {
    if (userId.isEmpty) return;
    final next = !_following;
    setState(() => _following = next);
    try {
      final repo = ref.read(momentsRepositoryProvider);
      if (next) {
        await repo.followUser(userId);
      } else {
        await repo.unfollowUser(userId);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _following = !next);
        showTopAppToast(context, 'Không đổi được trạng thái theo dõi');
      }
    }
  }

  /// Link chia sẻ trip công khai (deep link của app, đã chuẩn hoá ở
  /// deep_link_parser: travelplanner:// và https://travelplanner.app/
  /// đều về đường dẫn nội bộ).
  String get _shareLink =>
      'https://travelplanner.app/trip/${widget.tripId}';

  /// Toàn bộ lịch trình dạng text cho nút "Copy":
  /// tiêu đề + từng ngày (giờ + tên điểm).
  String _itineraryText(Trip trip) {
    final days = _groupByDay(trip);
    final dayIndexes = days.keys.toList()..sort();
    final buf = StringBuffer(trip.title);
    for (final di in dayIndexes) {
      final dayDate = _dayDate(trip, di);
      buf.writeln();
      buf.write('Ngày $di');
      if (dayDate != null) {
        buf.write(' · ${_vnWeekday(dayDate)} ${_ddMm(dayDate)}');
      }
      for (final stop in days[di]!) {
        buf.writeln();
        buf.write('${stop.time} ${stop.title}');
      }
    }
    return buf.toString();
  }

  /// Menu ⋯: sao chép liên kết thật + báo cáo chuyến đi.
  Future<void> _openMoreSheet(BuildContext context, Trip trip) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('Sao chép liên kết'),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: _shareLink));
                showTopAppToast(context, 'Đã sao chép liên kết');
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Báo cáo chuyến đi'),
              onTap: () {
                Navigator.pop(ctx);
                showReportSheet(
                  context,
                  ref,
                  targetType: 'post',
                  targetId: widget.tripId,
                  targetLabel: trip.title,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Thêm 1 điểm dừng của trip chia sẻ vào trip của mình (nút ⊕ ở danh
  /// sách gọn,). Backend chưa có endpoint thêm activity vào
  /// trip nên chỉ thêm cục bộ qua tripListProvider (như ⊕ ở "Mọi người
  /// hay đến"); không bịa sync server.
  Future<void> _addStopToMyTrip(
    BuildContext ctx,
    int dayIndex,
    TripActivity stop,
  ) async {
    final added = await showAddToTripSheet(
      ctx,
      ref,
      title: stop.title,
      category: stop.category,
      costVnd: stop.costVnd,
      time: stop.time,
    );
    if (!mounted) return;
    if (added) {
      setState(() => _addedStops.add('$dayIndex:${stop.id}'));
      showTopAppToast(context, 'Đã thêm');
    }
  }

  Widget _buildActionButtons(BuildContext context, Trip trip) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _ActionPill(
          icon: Icons.play_circle_outline,
          label: 'Video',
          onTap: () => showTopAppToast(
            context,
            'Video kỷ niệm chưa khả dụng trong bản này',
          ),
        ),
        _ActionPill(
          icon: Icons.map_outlined,
          label: 'Map',
          onTap: () => context.go('/map'),
        ),
        // Nút "Copy" cạnh Video / Map:
        // sao chép toàn bộ lịch trình thành text. Giữ nguyên pill
        // "Dùng lịch trình này" (nhân bản trip, có endpoint riêng)
        // hai nút làm hai việc khác nhau.
        _ActionPill(
          icon: Icons.copy,
          label: 'Copy',
          onTap: () {
            Clipboard.setData(
              ClipboardData(text: _itineraryText(trip)),
            );
            showTopAppToast(context, 'Đã sao chép lịch trình');
          },
        ),
        _ActionPill(
          icon: Icons.copy,
          label: 'Dùng lịch trình này',
          pink: true,
          onTap: _cloning ? null : () => _openCloneSheet(context, trip),
        ),
      ],
    );
  }

  /// Sheet xác nhận nhân bản: cho sửa tên bản sao, hiện rõ số điểm đến,
  /// ngày và phí 10 sao trước khi tạo.
  Future<void> _openCloneSheet(BuildContext context, Trip trip) async {
    final titleCtrl = TextEditingController(
      text: 'Bản sao của ${trip.title}',
    );
    final confirmedTitle = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dùng lịch trình này',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tạo 1 bản sao thành chuyến đi riêng của bạn với '
              '${trip.activities.length} điểm đến trong ${trip.dayCount} ngày '
              '(${trip.dateRangeLabel}).',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên chuyến đi mới',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Tạo bản sao tốn 10 sao (phí mở trip mới). Bản sao là chuyến '
              'đi riêng tư của bạn — bạn có thể sửa ngày, điểm đến sau.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Hủy'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, titleCtrl.text),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentPink,
                    ),
                    child: const Text('Tạo bản sao (10 sao)'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    if (confirmedTitle == null || !mounted) return;
    await _cloneTrip(trip, confirmedTitle);
  }

  Future<void> _cloneTrip(Trip trip, String title) async {
    setState(() => _cloning = true);
    try {
      final created = await ref
          .read(tripListProvider.notifier)
          .cloneTrip(trip.id, title: title);
      if (!mounted) return;
      showTopAppToast(context, 'Đã tạo bản sao chuyến đi');
      context.push('/trips/${created.id}');
    } on DioException catch (e) {
      if (!mounted) return;
      showTopAppToast(
        context,
        e.response?.statusCode == 402
            ? 'Chưa đủ 10 sao để tạo bản sao'
            : 'Không tạo được bản sao, thử lại sau',
      );
    } catch (_) {
      if (!mounted) return;
      showTopAppToast(context, 'Không tạo được bản sao, thử lại sau');
    } finally {
      if (mounted) setState(() => _cloning = false);
    }
  }

  /// "N ĐIỂM ĐẾN" + chip đếm theo từng nhóm (từ category thật của các
  /// hoạt động; server hiện đặt 'Tham quan' cho mọi hoạt động nên trip
  /// server có thể chỉ hiện 1 nhóm — đúng dữ liệu, không tự chia nhóm).
  Widget _buildStopsHeader(BuildContext context, Trip trip) {
    final counts = <String, int>{};
    for (final a in trip.activities) {
      counts[a.category] = (counts[a.category] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${trip.activities.length} ĐIỂM ĐẾN',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1.5,
            color: AppColors.textSecondary(context),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: counts.entries.map((e) {
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.cardBg(context),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _categoryIcon(e.key),
                    size: 18,
                    color: AppColors.textBody(context),
                  ),
                  const SizedBox(width: 6),
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary(context),
                        fontFamily: 'BeVietnamPro',
                      ),
                      children: [
                        TextSpan(
                          text: '${e.value} ',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(text: e.key),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildBudgetCard(BuildContext context, Trip trip) {
    final total = trip.totalExpenseVnd > 0
        ? trip.totalExpenseVnd
        : trip.budgetLimitVnd;
    // Nhóm chi phí theo danh mục (chỉ khi có chi phí thật).
    final byCat = <String, int>{};
    for (final e in trip.expenses) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amountVnd;
    }
    final split = byCat.entries
        .map((e) => (e.key, formatVndShort(e.value), _expenseColor(e.key)))
        .toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary(context),
                  fontFamily: 'BeVietnamPro',
                ),
                children: [
                  TextSpan(
                    text: '${formatVndShort(total)} ',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  TextSpan(
                    text: 'tổng · ${_perPersonLabel(trip)} / người',
                  ),
                ],
              ),
            ),
          ),
          if (split.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < split.length; i += 2)
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: i + 2 < split.length ? 10 : 0,
                          ),
                          child: _budgetRow(context, split[i]),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 1; i < split.length; i += 2)
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: i + 2 < split.length ? 10 : 0,
                          ),
                          child: _budgetRow(context, split[i]),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _budgetRow(
    BuildContext context,
    (String, String, Color) entry,
  ) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: entry.$3, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            entry.$1,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textPrimary(context),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          entry.$2,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStoryView(
    BuildContext context,
    Trip trip,
    Map<int, List<TripActivity>> days,
    List<int> dayIndexes,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var di = 0; di < dayIndexes.length; di++) ...[
          if (di > 0) const SizedBox(height: 28),
          _buildDayStory(
            context,
            trip,
            dayIndexes[di],
            days[dayIndexes[di]]!,
          ),
        ],
      ],
    );
  }

  Widget _buildDayStory(
    BuildContext context,
    Trip trip,
    int dayIndex,
    List<TripActivity> stops,
  ) {
    final dayDate = _dayDate(trip, dayIndex);
    final dateLabel = dayDate == null
        ? ''
        : ' · ${_vnWeekday(dayDate)} ${_ddMm(dayDate)}';
    final timeRange = stops.isEmpty
        ? ''
        : '${stops.first.time} – ${stops.last.time}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NGÀY $dayIndex$dateLabel',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ngày $dayIndex',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    '${stops.length} điểm · $timeRange',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Transform.rotate(
              angle: -0.21,
              child: Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary, width: 2),
                ),
                child: Text(
                  'DAY\n${dayIndex.toString().padLeft(2, '0')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...stops.indexed.map((entry) {
          final i = entry.$1;
          final stop = entry.$2;
          return Padding(
            padding: EdgeInsets.only(
              bottom: i == stops.length - 1 ? 0 : 14,
            ),
            child: _storyPolaroid(
              context,
              photoForStop(stop.title, i),
              stop,
            ),
          );
        }),
      ],
    );
  }

  Widget _storyPolaroid(
    BuildContext context,
    String img,
    TripActivity stop,
  ) {
    // Chạm ảnh polaroid -> xem ảnh toàn màn hình.
    return GestureDetector(
      onTap: () => openPhotoViewer(
        context,
        PhotoViewerArgs(
          images: [img],
          title: stop.title,
          subtitle: stop.note ?? stop.category,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppColors.isDark(context) ? null : AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AppImage(
                  path: img,
                  width: double.infinity,
                  height: 176,
                  borderRadius: 10,
                ),
                Positioned(
                  top: -10,
                  right: -6,
                  child: Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8590C),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      stop.time,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              stop.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              stop.note ?? stop.category,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            if (stop.costVnd > 0) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.screenBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  formatVndShort(stop.costVnd),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompactView(
    BuildContext context,
    Trip trip,
    Map<int, List<TripActivity>> days,
    List<int> dayIndexes,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var di = 0; di < dayIndexes.length; di++) ...[
          if (di > 0) const SizedBox(height: 24),
          _buildDayCompact(
            context,
            trip,
            dayIndexes[di],
            days[dayIndexes[di]]!,
          ),
        ],
      ],
    );
  }

  Widget _buildDayCompact(
    BuildContext context,
    Trip trip,
    int dayIndex,
    List<TripActivity> stops,
  ) {
    final dayDate = _dayDate(trip, dayIndex);
    final dateLabel = dayDate == null
        ? ''
        : ' · ${_vnWeekday(dayDate)} ${_ddMm(dayDate)}';
    final dayTotal = stops.fold<int>(0, (sum, s) => sum + s.costVnd);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'NGÀY $dayIndex$dateLabel',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ),
            if (dayTotal > 0)
              Text(
                formatVndShort(dayTotal),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary(context),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ...stops.asMap().entries.map(
          (entry) {
            final stop = entry.value;
            final key = '$dayIndex:${stop.id}';
            final added = _addedStops.contains(key);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 46,
                    child: Text(
                      stop.time,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.cardBg(context),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _categoryIcon(stop.category),
                      size: 17,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stop.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Text(
                          stop.costVnd > 0
                              ? '${stop.note ?? stop.category} · ${formatVndShort(stop.costVnd)}'
                              : (stop.note ?? stop.category),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // ⊕ thêm điểm này vào trip của mình; sau
                  // khi thêm thì nút biến mất (điểm đầu tiên trong ảnh
                  // thật cũng không còn ⊕).
                  if (!added)
                    GestureDetector(
                      onTap: () =>
                          _addStopToMyTrip(context, dayIndex, stop),
                      child: Icon(
                        Icons.add_circle_outline,
                        size: 24,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, this.flex = 1});

  final String label;
  final String value;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // FittedBox scaleDown + không xuống dòng: nhãn/giá trị dài
          // (số tiền mỗi người) tự thu nhỏ vừa cột thay vì rớt dòng
          // hay tràn ở màn 320px.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                color: AppColors.textSecondary(context),
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: AppColors.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.pink = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool pink;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: pink ? AppColors.accentPink : AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(22),
          border: pink ? null : Border.all(color: AppColors.border(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: pink ? Colors.white : AppColors.textPrimary(context),
            ),
            const SizedBox(width: 6),
            // Nhãn dài ("Dùng lịch trình này") tự thu nhỏ vừa pill ở
            // màn hẹp/cỡ chữ lớn thay vì tràn RenderFlex.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: pink
                        ? Colors.white
                        : AppColors.textPrimary(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
