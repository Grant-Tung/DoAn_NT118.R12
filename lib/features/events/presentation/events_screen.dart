import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/animated_widgets.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_ui_widgets.dart';
import '../../auth/application/auth_provider.dart';
import '../../booking/data/booking_models.dart';
import '../../booking/presentation/booking_confirm_sheet.dart';
import '../application/events_provider.dart';
import '../data/events_models.dart';
import '../data/events_repository.dart';

String _fmtDateTime(DateTime d) =>
    '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Giá vé hiển thị: `250.000đ/vé`, 0 = miễn phí.
String _fmtTicketPrice(EventItem event) => event.ticketPriceVnd > 0
    ? '${formatDotCount(event.ticketPriceVnd)}đ/vé'
    : 'Miễn phí';

/// Draft đặt vé sự kiện cho booking core (ngày mặc định = giờ bắt đầu).
BookingDraft _eventDraft(EventItem event) => BookingDraft(
  kind: BookingKind.event,
  itemId: event.id,
  title: event.title,
  unitPriceVnd: event.ticketPriceVnd,
  city: event.city,
  image: event.image,
  defaultDate: event.startTime,
  quantityLabel: 'Số vé',
  dateLabel: 'Ngày sự kiện',
  unitLabel: 'vé',
  partnerName: 'Ban tổ chức sự kiện',
  note: '${event.category} · ${_fmtDateTime(event.startTime)}',
);

/// Mở sheet xác nhận đặt vé; đặt thành công thì toast và gọi [onBooked]
/// (màn chi tiết dùng để đánh dấu "Đã đặt vé", không đụng luồng
/// Tham gia/Quan tâm hiện có).
Future<void> _bookEvent(
  BuildContext context,
  EventItem event, {
  VoidCallback? onBooked,
}) async {
  final record = await showBookingConfirmSheet(context, _eventDraft(event));
  if (record == null || !context.mounted) return;
  onBooked?.call();
  showTopAppToast(context, 'Đặt vé thành công.');
}

/// Sự kiện + Gặp gỡ.
/// Backend: `/events` (list/mine/detail/create/attend),
/// `/meetups` (list/mine/create/context) — xem `events_repository.dart`.
/// LƯU Ý: backend KHÔNG có endpoint hủy tham gia sự kiện — chỉ đổi
/// trạng thái going/interested; cũng KHÔNG có endpoint xóa meetup.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  int _tab = 0; // 0 = Sự kiện · 1 = Gặp gỡ

  /// Loại sự kiện đang lọc ('Tất cả' = không lọc). Lọc thật trên client
  /// kết hợp với chip thành phố (provider đã lọc thành phố qua repo).
  String _category = 'Tất cả';

  /// Chỉ 3 thành phố có dữ liệu mẫu — bỏ Đà Nẵng (trống) để không có
  /// bộ lọc rỗng.
  static const _cities = ['Tất cả', 'Hà Nội', 'Huế', 'Đà Lạt'];

  void _clearFilters() {
    setState(() => _category = 'Tất cả');
    if (ref.read(eventsProvider).selectedCity != 'Tất cả') {
      ref.read(eventsProvider.notifier).selectCity('Tất cả');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsProvider);
    // `/events/mine` của server = đã tạo HOẶC đã tham gia — phân biệt
    // bằng creatorId so với tài khoản hiện tại.
    final myId = ref.watch(authProvider).user?.id;
    final myIds = state.myEvents.map((e) => e.id).toSet();

    // Chip loại suy ra từ dữ liệu đang có (đã lọc thành phố) nên loại
    // nào hiện cũng có ít nhất 1 sự kiện; loại đang chọn được giữ lại
    // kể cả khi đổi thành phố làm nó rỗng — lúc đó empty state có nút
    // xóa bộ lọc xử lý.
    final categories = <String>{
      for (final e in state.events) e.category,
      if (_category != 'Tất cả') _category,
    }.toList()..sort();
    final visibleEvents = _category == 'Tất cả'
        ? state.events
        : state.events.where((e) => e.category == _category).toList();
    // Gặp gỡ lọc thành phố trên client (repo không nhận tham số city).
    final visibleMeetups = state.selectedCity == 'Tất cả'
        ? state.meetups
        : state.meetups.where((m) => m.city == state.selectedCity).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Sự kiện & gặp gỡ')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _tab == 0
            ? _openEventCreateSheet(context)
            : _openMeetupCreateSheet(context),
        icon: const Icon(Icons.add),
        label: Text(_tab == 0 ? 'Tạo sự kiện' : 'Tạo gặp gỡ'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(eventsProvider.notifier).loadAll(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedToggle(
              options: const ['Sự kiện', 'Gặp gỡ'],
              selectedIndex: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 12),
            // Chip thành phố áp dụng cho cả 2 tab. Wrap để mọi chip
            // đều nhìn thấy/chạm được ở màn hẹp, không giấu sau cuộn ngang.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _cities
                  .map(
                    (c) => AppFilterChip(
                      label: c,
                      selected: state.selectedCity == c,
                      onTap: () =>
                          ref.read(eventsProvider.notifier).selectCity(c),
                    ),
                  )
                  .toList(),
            ),
            if (_tab == 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in ['Tất cả', ...categories])
                    AppFilterChip(
                      label: c,
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (state.isLoading && state.events.isEmpty && _tab == 0 ||
                state.isLoading && state.meetups.isEmpty && _tab == 1)
              ...List.generate(
                3,
                (_) => const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: _EventCardSkeleton(),
                ),
              )
            else if (state.error != null &&
                ((_tab == 0 && state.events.isEmpty) ||
                    (_tab == 1 && state.meetups.isEmpty)))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary(context)),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          ref.read(eventsProvider.notifier).loadAll(),
                      child: Text(AppStrings.of(context, 'retry')),
                    ),
                  ],
                ),
              )
            else if (_tab == 0)
              if (state.events.isEmpty)
                AppEmptyState(
                  icon: Icons.event_outlined,
                  title: 'Chưa có sự kiện nào',
                  subtitle:
                      'Tạo sự kiện đầu tiên để rủ mọi người '
                      'cùng tham gia.',
                  actionLabel: 'Tạo sự kiện',
                  onAction: () => _openEventCreateSheet(context),
                )
              else if (visibleEvents.isEmpty)
                AppEmptyState(
                  icon: Icons.search_off_outlined,
                  title: 'Không có sự kiện phù hợp',
                  subtitle:
                      'Không có sự kiện $_category ở '
                      '${state.selectedCity}. Thử xóa bộ lọc để xem '
                      'tất cả sự kiện.',
                  actionLabel: 'Xóa bộ lọc',
                  onAction: _clearFilters,
                )
              else
                ...visibleEvents.map(
                  (e) => _EventCard(
                    event: e,
                    isMine: myId != null && e.creatorId == myId,
                    isJoined: myIds.contains(e.id),
                    onTap: () => context.push('/events/${e.id}'),
                    onBook: () => _bookEvent(context, e),
                  ),
                )
            else if (state.meetups.isEmpty)
              AppEmptyState(
                icon: Icons.groups_outlined,
                title: 'Chưa có gặp gỡ nào',
                subtitle:
                    'Tạo một buổi gặp gỡ để hẹn mọi người '
                    'cùng đi chơi.',
                actionLabel: 'Tạo gặp gỡ',
                onAction: () => _openMeetupCreateSheet(context),
              )
            else if (visibleMeetups.isEmpty)
              AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'Không có gặp gỡ phù hợp',
                subtitle:
                    'Chưa có buổi gặp gỡ nào ở '
                    '${state.selectedCity}. Thử xóa bộ lọc để xem '
                    'tất cả gặp gỡ.',
                actionLabel: 'Xóa bộ lọc',
                onAction: _clearFilters,
              )
            else
              ...visibleMeetups.map(
                (m) => _MeetupCard(
                  meetup: m,
                  onTap: () => _openMeetupDetailSheet(context, m),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openMeetupDetailSheet(BuildContext context, MeetupItem meetup) {
    var registered = false;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meetup.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${meetup.city.isEmpty ? '' : '${meetup.city} · '}'
                '${_fmtDateTime(meetup.time)}',
                style: TextStyle(color: AppColors.textSecondary(ctx)),
              ),
              if (meetup.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(meetup.description),
              ],
              const SizedBox(height: 8),
              Text(
                'Tọa độ: ${meetup.lat.toStringAsFixed(5)}, '
                '${meetup.lng.toStringAsFixed(5)}'
                '${meetup.distanceKm != null ? ' · cách bạn ${meetup.distanceKm} km' : ''}',
                style: TextStyle(color: AppColors.textSecondary(ctx)),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: registered
                      ? null
                      : () {
                          setSheetState(() => registered = true);
                          showTopAppToast(ctx, 'Đã đăng ký tham gia gặp gỡ.');
                        },
                  icon: Icon(
                    registered
                        ? Icons.check_circle_outline
                        : Icons.how_to_reg_outlined,
                  ),
                  label: Text(registered ? 'Đã đăng ký' : 'Đăng ký tham gia'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text:
                            '${meetup.lat.toStringAsFixed(5)}, ${meetup.lng.toStringAsFixed(5)}',
                      ),
                    );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      showTopAppToast(context, 'Đã sao chép tọa độ.');
                    }
                  },
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Sao chép tọa độ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openEventCreateSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EventCreateSheet(
        onSubmit: (title, desc, city, start, end) async {
          final err = await ref
              .read(eventsProvider.notifier)
              .createEvent(
                title: title,
                description: desc,
                city: city,
                startTime: start,
                endTime: end,
              );
          if (!context.mounted) return;
          showTopAppToast(context, err ?? 'Đã tạo sự kiện.');
        },
      ),
    );
  }

  void _openMeetupCreateSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MeetupCreateSheet(
        onSubmit: (title, desc, lat, lng, time) async {
          final err = await ref
              .read(eventsProvider.notifier)
              .createMeetup(
                title: title,
                description: desc,
                lat: lat,
                lng: lng,
                time: time,
              );
          if (!context.mounted) return;
          showTopAppToast(context, err ?? 'Đã tạo gặp gỡ.');
        },
      ),
    );
  }
}

/// Skeleton thẻ sự kiện lúc đang tải (dùng chung SkeletonBox).
class _EventCardSkeleton extends StatelessWidget {
  const _EventCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const SkeletonBox(width: 40, height: 40, borderRadius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonBox(width: double.infinity, height: 14),
                  const SizedBox(height: 8),
                  SkeletonBox(
                    width: MediaQuery.of(context).size.width * 0.45,
                    height: 12,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.isMine,
    required this.isJoined,
    required this.onTap,
    required this.onBook,
  });

  final EventItem event;

  /// Do chính tôi tạo.
  final bool isMine;

  /// Tôi đã tham gia (nằm trong `/events/mine` nhưng không phải người tạo).
  final bool isJoined;

  /// Chạm thẻ mở chi tiết; nút Đặt vé mở sheet xác nhận đặt vé.
  final VoidCallback onTap;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final count = event.attendeeCount;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event.image.isNotEmpty)
              AppImage(path: event.image, width: double.infinity, height: 140),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        label: Text(event.category),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (isMine)
                        const Chip(
                          label: Text('Của tôi'),
                          visualDensity: VisualDensity.compact,
                        )
                      else if (isJoined)
                        const Chip(
                          label: Text('Đã tham gia'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${event.city.isEmpty ? AppStrings.of(context, 'unknownCity') : event.city} · '
                    '${_fmtDateTime(event.startTime)}',
                    style: TextStyle(color: AppColors.textSecondary(context)),
                  ),
                  if (count != null && count > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '$count người tham gia',
                      style: TextStyle(color: AppColors.textSecondary(context)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Wrap để giá + nút không tràn ở màn hẹp 320px;
                  // giá không ellipsis.
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        _fmtTicketPrice(event),
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: onBook,
                        icon: const Icon(
                          Icons.confirmation_number_outlined,
                          size: 18,
                        ),
                        label: const Text('Đặt vé'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeetupCard extends StatelessWidget {
  const _MeetupCard({required this.meetup, required this.onTap});

  final MeetupItem meetup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.groups_outlined),
        title: Text(
          meetup.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${meetup.city.isEmpty ? '' : '${meetup.city} · '}'
          '${_fmtDateTime(meetup.time)}'
          '${meetup.distanceKm != null ? ' · cách bạn ${meetup.distanceKm} km' : ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// Chi tiết sự kiện: thông tin + người tham gia + nút Tham gia/Quan tâm.
///
/// Trạng thái của tôi được suy ra từ danh sách attendees + tài khoản hiện
/// tại (backend KHÔNG có endpoint hủy tham gia — chỉ đổi trạng thái
/// going/interested — nên khi đã tham gia thì nút hiện rõ "Đã tham gia"
/// thay vì cho bấm lại; muốn đổi ý thì chuyển sang "Quan tâm").
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  bool _busy = false;

  /// Đã đặt vé thành công trong phiên xem này (chỉ đánh dấu hiển thị,
  /// không thay đổi luồng Tham gia/Quan tâm).
  bool _booked = false;

  Future<void> _attend(String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(eventsRepositoryProvider);
      await repo.attendEvent(widget.eventId, status);
      if (!mounted) return;
      showTopAppToast(
        context,
        status == 'going' ? 'Đã đăng ký tham gia.' : 'Đã bày tỏ quan tâm.',
      );
      ref.invalidate(eventDetailProvider(widget.eventId));
    } catch (_) {
      // Không dump raw exception lên toast (dài nhiều dòng, dễ tràn).
      if (mounted) {
        showTopAppToast(context, 'Thất bại. Kiểm tra mạng rồi thử lại.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(eventDetailProvider(widget.eventId));

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.of(context, 'eventDetailTitle'))),
      body: detail.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            SkeletonBox(width: 220, height: 24),
            SizedBox(height: 12),
            SkeletonBox(width: double.infinity, height: 14),
            SizedBox(height: 8),
            SkeletonBox(width: 180, height: 14),
            SizedBox(height: 24),
            SkeletonBox(width: double.infinity, height: 48),
          ],
        ),
        // lỗi tải sự kiện có nút thử lại (mẫu Feed) thay vì chỉ
        // 1 dòng chữ như trước đây.
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppStrings.of(context, 'eventLoadError')),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () =>
                      ref.invalidate(eventDetailProvider(widget.eventId)),
                  child: Text(AppStrings.of(context, 'retry')),
                ),
              ],
            ),
          ),
        ),
        data: (d) {
          final event = d.event;
          final going = d.attendees.where((a) => a.status == 'going').length;
          final interested = d.attendees
              .where((a) => a.status == 'interested')
              .length;
          final myId = ref.watch(authProvider).user?.id;
          final myStatus = myId == null
              ? null
              : d.attendees
                    .where((a) => a.userId == myId)
                    .map((a) => a.status)
                    .firstOrNull;
          final alreadyGoing = myStatus == 'going';
          final alreadyInterested = myStatus == 'interested';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (event.image.isNotEmpty) ...[
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AppImage(
                    path: event.image,
                    width: double.infinity,
                    borderRadius: 16,
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(event.category),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (_booked)
                    const Chip(
                      avatar: Icon(Icons.check_circle_outline, size: 18),
                      label: Text('Đã đặt vé'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                event.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${event.city.isEmpty ? AppStrings.of(context, 'unknownCity') : event.city} · '
                '${_fmtDateTime(event.startTime)} — ${_fmtDateTime(event.endTime)}',
                style: TextStyle(color: AppColors.textSecondary(context)),
              ),
              const SizedBox(height: 4),
              Text(
                'Giá vé: ${_fmtTicketPrice(event)}',
                softWrap: false,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (event.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(event.description),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _bookEvent(
                    context,
                    event,
                    onBooked: () {
                      if (mounted) setState(() => _booked = true);
                    },
                  ),
                  icon: const Icon(Icons.confirmation_number_outlined),
                  label: const Text('Đặt vé'),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppStrings.of(context, 'attendeesLine')
                    .replaceFirst('{going}', '$going')
                    .replaceFirst('{interested}', '$interested'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy || alreadyGoing
                          ? null
                          : () => _attend('going'),
                      icon: alreadyGoing
                          ? const Icon(Icons.check, size: 18)
                          : const Icon(Icons.group_add_outlined, size: 18),
                      label: Text(
                        alreadyGoing
                            ? AppStrings.of(context, 'joined')
                            : AppStrings.of(context, 'join'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy || alreadyInterested
                          ? null
                          : () => _attend('interested'),
                      icon: alreadyInterested
                          ? const Icon(Icons.check, size: 18)
                          : const Icon(Icons.favorite_border, size: 18),
                      label: Text(
                        alreadyInterested
                            ? AppStrings.of(context, 'alreadyInterested')
                            : AppStrings.of(context, 'interested'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Chưa có cách hủy tham gia trên server — muốn đổi ý thì '
                'chuyển sang "Quan tâm" hoặc liên hệ người tạo sự kiện.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EventCreateSheet extends StatefulWidget {
  const _EventCreateSheet({required this.onSubmit});

  final Future<void> Function(
    String title,
    String desc,
    String city,
    DateTime start,
    DateTime end,
  )
  onSubmit;

  @override
  State<_EventCreateSheet> createState() => _EventCreateSheetState();
}

class _EventCreateSheetState extends State<_EventCreateSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _city = 'Hà Nội';
  DateTime _start = DateTime.now().add(const Duration(days: 1, hours: 9));
  DateTime _end = DateTime.now().add(const Duration(days: 1, hours: 11));

  Future<void> _pickDateTime({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    onPicked(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tạo sự kiện',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên sự kiện *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _city,
              decoration: const InputDecoration(
                labelText: 'Thành phố',
                border: OutlineInputBorder(),
              ),
              items: const [
                'Hà Nội',
                'Đà Lạt',
                'Huế',
                'Đà Nẵng',
                'TP. HCM',
              ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setState(() => _city = v ?? _city),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bắt đầu'),
              subtitle: Text(_fmtDateTime(_start)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () => _pickDateTime(
                initial: _start,
                onPicked: (d) => setState(() {
                  _start = d;
                  if (_end.isBefore(_start)) {
                    _end = _start.add(const Duration(hours: 2));
                  }
                }),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kết thúc'),
              subtitle: Text(_fmtDateTime(_end)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () => _pickDateTime(
                initial: _end,
                onPicked: (d) => setState(() => _end = d),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (_titleCtrl.text.trim().isEmpty) {
                    showTopAppToast(context, 'Nhập tên sự kiện.');
                    return;
                  }
                  if (!_end.isAfter(_start)) {
                    showTopAppToast(
                      context,
                      'Giờ kết thúc phải sau giờ bắt đầu.',
                    );
                    return;
                  }
                  Navigator.of(context).pop();
                  await widget.onSubmit(
                    _titleCtrl.text.trim(),
                    _descCtrl.text.trim(),
                    _city,
                    _start,
                    _end,
                  );
                },
                child: const Text('Tạo sự kiện'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeetupCreateSheet extends StatefulWidget {
  const _MeetupCreateSheet({required this.onSubmit});

  final Future<void> Function(
    String title,
    String desc,
    double lat,
    double lng,
    DateTime time,
  )
  onSubmit;

  @override
  State<_MeetupCreateSheet> createState() => _MeetupCreateSheetState();
}

class _MeetupCreateSheetState extends State<_MeetupCreateSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _latCtrl = TextEditingController(text: '21.0285');
  final _lngCtrl = TextEditingController(text: '105.8542');
  DateTime _time = DateTime.now().add(const Duration(days: 1, hours: 9));

  Future<void> _useCurrentLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!mounted) return;
        showTopAppToast(context, 'Chưa có quyền vị trí.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      setState(() {
        _latCtrl.text = pos.latitude.toStringAsFixed(5);
        _lngCtrl.text = pos.longitude.toStringAsFixed(5);
      });
    } catch (e) {
      if (!mounted) return;
      showTopAppToast(context, 'Không lấy được vị trí: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tạo gặp gỡ',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Tiêu đề *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Vĩ độ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Kinh độ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _useCurrentLocation,
              icon: const Icon(Icons.my_location),
              label: const Text('Dùng vị trí hiện tại'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Thời gian'),
              subtitle: Text(_fmtDateTime(_time)),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _time,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (date == null || !mounted) return;
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(_time),
                );
                if (time == null) return;
                setState(
                  () => _time = DateTime(
                    date.year,
                    date.month,
                    date.day,
                    time.hour,
                    time.minute,
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (_titleCtrl.text.trim().isEmpty) {
                    showTopAppToast(context, 'Nhập tiêu đề.');
                    return;
                  }
                  final lat = double.tryParse(_latCtrl.text.trim());
                  final lng = double.tryParse(_lngCtrl.text.trim());
                  if (lat == null || lng == null) {
                    showTopAppToast(context, 'Tọa độ không hợp lệ.');
                    return;
                  }
                  Navigator.of(context).pop();
                  await widget.onSubmit(
                    _titleCtrl.text.trim(),
                    _descCtrl.text.trim(),
                    lat,
                    lng,
                    _time,
                  );
                },
                child: const Text('Tạo gặp gỡ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
