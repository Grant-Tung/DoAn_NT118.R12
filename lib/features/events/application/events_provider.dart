import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../marketplace/data/public_catalog_repository.dart';
import '../data/events_models.dart';
import '../data/events_repository.dart';

class EventsState {
  const EventsState({
    this.events = const [],
    this.meetups = const [],
    this.myEvents = const [],
    this.isLoading = false,
    this.error,
    this.selectedCity = 'Tất cả',
  });

  final List<EventItem> events;
  final List<MeetupItem> meetups;
  final List<EventItem> myEvents;
  final bool isLoading;
  final String? error;
  final String selectedCity;

  EventsState copyWith({
    List<EventItem>? events,
    List<MeetupItem>? meetups,
    List<EventItem>? myEvents,
    bool? isLoading,
    String? error,
    String? selectedCity,
  }) => EventsState(
    events: events ?? this.events,
    meetups: meetups ?? this.meetups,
    myEvents: myEvents ?? this.myEvents,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    selectedCity: selectedCity ?? this.selectedCity,
  );
}

class EventsNotifier extends Notifier<EventsState> {
  @override
  EventsState build() {
    Future.microtask(loadAll);
    return const EventsState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(eventsRepositoryProvider);
    try {
      var events = await repo.listEvents(city: state.selectedCity);
      // §7.2: fallback sang sự kiện công khai (`GET /public/events`)
      // khi `/events` trả rỗng — cùng shape EventOut nên hiển thị được
      // ngay trên màn Sự kiện mà không cần sửa màn hình.
      if (events.isEmpty) {
        try {
          final publicEvents = await ref
              .read(publicCatalogRepositoryProvider)
              .getPublicEvents();
          final city = state.selectedCity;
          events = city == 'Tất cả'
              ? publicEvents
              : publicEvents
                    .where((e) => e.city == city || e.city.isEmpty)
                    .toList();
        } catch (_) {}
      }
      final meetups = await repo.listMeetups();
      final mine = await repo.myEvents();
      // Sắp xếp theo giờ bắt đầu tăng dần (sự kiện gần nhất lên trước) —
      // đặc tả không quy định thứ tự nên dùng mặc định hợp lý này.
      // Sắp xếp trên BẢN SAO: repo có thể trả list không sửa được
      // (vd: `const []` của repo rỗng trong test) — sort trực tiếp sẽ throw.
      events = List.of(events)
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      state = state.copyWith(
        events: events,
        meetups: meetups,
        myEvents: mine,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        // Không dump raw exception lên màn hình (từng gây tràn ở Auth).
        error: 'Không tải được sự kiện. Kiểm tra mạng rồi thử lại.',
      );
    }
  }

  Future<void> selectCity(String city) async {
    if (city == state.selectedCity) return;
    state = state.copyWith(selectedCity: city);
    await loadAll();
  }

  /// Tạo sự kiện. Trả về thông báo lỗi (null khi thành công).
  Future<String?> createEvent({
    required String title,
    required String description,
    required String city,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    final repo = ref.read(eventsRepositoryProvider);
    try {
      final created = await repo.createEvent(
        title: title,
        description: description,
        city: city,
        startTime: startTime,
        endTime: endTime,
      );
      final events = [created, ...state.events]
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      state = state.copyWith(events: events);
      return null;
    } catch (e) {
      return 'Tạo sự kiện thất bại: $e';
    }
  }

  /// Tạo gặp gỡ. Trả về thông báo lỗi (null khi thành công).
  Future<String?> createMeetup({
    required String title,
    required String description,
    required double lat,
    required double lng,
    required DateTime time,
  }) async {
    final repo = ref.read(eventsRepositoryProvider);
    try {
      final created = await repo.createMeetup(
        title: title,
        description: description,
        lat: lat,
        lng: lng,
        time: time,
      );
      state = state.copyWith(meetups: [created, ...state.meetups]);
      return null;
    } catch (e) {
      return 'Tạo gặp gỡ thất bại: $e';
    }
  }
}

final eventsProvider = NotifierProvider<EventsNotifier, EventsState>(
  EventsNotifier.new,
);

/// Chi tiết 1 sự kiện + người tham gia (load riêng theo id).
final eventDetailProvider =
    FutureProvider.family<
      ({EventItem event, List<EventAttendee> attendees}),
      String
    >((ref, eventId) async {
      final repo = ref.read(eventsRepositoryProvider);
      return repo.getEvent(eventId);
    });
