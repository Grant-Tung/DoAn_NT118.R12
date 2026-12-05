import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home_widget/data/home_widget_service.dart';
import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';

/// Chọn chuyến đi sắp tới / đang diễn ra để nhắc trên Home (§4.1).
/// Ưu tiên chuyến đang diễn ra, sau đó là chuyến bắt đầu gần nhất.
/// Chuyến đã kết thúc (endDate trước hôm nay) bị bỏ qua.
/// Trip không có startDate/endDate thì không xét được — trả null.
Trip? pickUpcomingTrip(List<Trip> trips, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  Trip? ongoing;
  Trip? nearestUpcoming;
  for (final trip in trips) {
    final start = trip.startDate;
    final end = trip.endDate;
    if (start == null || end == null) continue;
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    if (endDay.isBefore(today)) continue;
    if (!startDay.isAfter(today)) {
      // Đang diễn ra.
      ongoing ??= trip;
      continue;
    }
    if (nearestUpcoming == null ||
        startDay.isBefore(nearestUpcoming.startDate!)) {
      nearestUpcoming = trip;
    }
  }
  return ongoing ?? nearestUpcoming;
}

/// Hoạt động tiếp theo trong ngày của 1 chuyến đi (theo ngày hôm nay).
/// Trả về null khi hôm nay không nằm trong khoảng ngày của trip hoặc
/// trip không có hoạt động nào trong ngày.
TripActivity? nextActivityToday(Trip trip, DateTime now) {
  final start = trip.startDate;
  final end = trip.endDate;
  if (start == null || end == null) return null;
  final today = DateTime(now.year, now.month, now.day);
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day);
  if (today.isBefore(startDay) || today.isAfter(endDay)) return null;
  final dayIndex = today.difference(startDay).inDays + 1;
  final todays = trip.activities
      .where((a) => a.dayIndex == dayIndex)
      .toList()
    ..sort((a, b) => a.time.compareTo(b.time));
  if (todays.isEmpty) return null;
  final nowMinutes = now.hour * 60 + now.minute;
  for (final a in todays) {
    final parts = a.time.split(':');
    final minutes =
        (int.tryParse(parts.firstOrNull ?? '') ?? 0) * 60 +
        (int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0);
    if (minutes >= nowMinutes) return a;
  }
  return todays.first;
}

class HomeState {
  const HomeState({this.upcomingTrip, this.nextActivity, this.nextTripTitle});

  final Trip? upcomingTrip;

  /// Hoạt động tiếp theo trong ngày (chỉ khi trip đang diễn ra hôm nay).
  final TripActivity? nextActivity;
  final String? nextTripTitle;

  HomeState copyWith({
    Trip? upcomingTrip,
    TripActivity? nextActivity,
    String? nextTripTitle,
  }) => HomeState(
    upcomingTrip: upcomingTrip ?? this.upcomingTrip,
    nextActivity: nextActivity ?? this.nextActivity,
    nextTripTitle: nextTripTitle ?? this.nextTripTitle,
  );
}

class HomeNotifier extends Notifier<HomeState> {
  @override
  HomeState build() {
    final trips = ref.watch(tripListProvider);
    final now = DateTime.now();
    final upcoming = pickUpcomingTrip(trips, now);
    TripActivity? next;
    String? nextTitle;
    if (upcoming != null) {
      next = nextActivityToday(upcoming, now);
      if (next != null) nextTitle = upcoming.title;
    }
    // P2-4: đẩy chuyến sắp tới lên widget màn hình chính Android.
    Future.microtask(
      () => ref.read(homeWidgetServiceProvider).updateTrip(
        title: upcoming?.title,
        dates: upcoming?.dateRangeLabel,
      ),
    );
    return HomeState(
      upcomingTrip: upcoming,
      nextActivity: next,
      nextTripTitle: nextTitle,
    );
  }
}

final homeProvider = NotifierProvider<HomeNotifier, HomeState>(
  HomeNotifier.new,
);
