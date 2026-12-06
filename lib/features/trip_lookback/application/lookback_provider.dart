import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trip_detail/application/trip_provider.dart';
import '../../trip_detail/data/trip_models.dart';
import '../data/lookback_models.dart';

/// Danh sách trip đã qua (endDate trong quá khứ) — nguồn duy nhất là
/// `tripListProvider` (GET /trips đã có); KHÔNG thêm endpoint mới.
/// Chưa có endpoint sao-theo-trip nên lookback không hiện "sao đã nhận".
final pastTripsProvider = Provider<List<Trip>>(
  (ref) => pastTrips(ref.watch(tripListProvider)),
);
