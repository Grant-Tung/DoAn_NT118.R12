import '../../trip_detail/data/trip_models.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Ngày kết thúc của trip để xét "đã qua": ưu tiên `endDate`, thiếu thì
/// suy ra từ `startDate + dayCount - 1` (cùng quy ước với
/// `pickNearestUpcomingOrActiveTrip`); không có ngày nào thì null.
DateTime? lookbackEndDate(Trip trip) {
  if (trip.endDate != null) return _dateOnly(trip.endDate!);
  if (trip.startDate != null) {
    final days = trip.dayCount > 0 ? trip.dayCount - 1 : 0;
    return _dateOnly(trip.startDate!.add(Duration(days: days)));
  }
  return null;
}

/// Trip "đã qua" = ngày kết thúc trước hôm nay. Chuyến đang diễn ra
/// (hôm nay nằm trong [startDate, endDate]) và chuyến sắp tới không
/// vào lookback. Trip không có ngày nào thì không xác định được → loại.
bool isPastTrip(Trip trip, {DateTime? now}) {
  final end = lookbackEndDate(trip);
  if (end == null) return false;
  return end.isBefore(_dateOnly(now ?? DateTime.now()));
}

/// Các trip đã qua, xếp theo ngày kết thúc mới nhất trước.
List<Trip> pastTrips(List<Trip> trips, {DateTime? now}) {
  final past = trips.where((t) => isPastTrip(t, now: now)).toList();
  past.sort((a, b) {
    final ea = lookbackEndDate(a);
    final eb = lookbackEndDate(b);
    if (ea == null && eb == null) return 0;
    if (ea == null) return 1;
    if (eb == null) return -1;
    return eb.compareTo(ea);
  });
  return past;
}

/// Tổng chi theo từng nhóm (Ăn uống / Di chuyển / ...) của 1 trip.
Map<String, int> expenseByCategory(Trip trip) {
  final totals = <String, int>{};
  for (final e in trip.expenses) {
    totals[e.category] = (totals[e.category] ?? 0) + e.amountVnd;
  }
  return totals;
}
