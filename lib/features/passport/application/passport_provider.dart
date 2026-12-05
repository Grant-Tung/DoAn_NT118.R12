import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/passport_models.dart';
import '../data/passport_repository.dart';

class PassportState {
  const PassportState({
    this.passport = const Passport(),
    this.timeline = const [],
    this.mapPoints = const [],
    this.locations = const [],
    this.isLoading = false,
    this.error,
  });

  final Passport passport;
  final List<PassportTimelineItem> timeline;
  final List<PassportMapPoint> mapPoints;
  final List<PassportLocation> locations;
  final bool isLoading;
  final String? error;

  PassportState copyWith({
    Passport? passport,
    List<PassportTimelineItem>? timeline,
    List<PassportMapPoint>? mapPoints,
    List<PassportLocation>? locations,
    bool? isLoading,
    String? error,
  }) => PassportState(
    passport: passport ?? this.passport,
    timeline: timeline ?? this.timeline,
    mapPoints: mapPoints ?? this.mapPoints,
    locations: locations ?? this.locations,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class PassportNotifier extends Notifier<PassportState> {
  @override
  PassportState build() {
    Future.microtask(loadAll);
    return const PassportState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(passportRepositoryProvider);
    Passport passport = state.passport;
    List<PassportTimelineItem> timeline = state.timeline;
    List<PassportMapPoint> mapPoints = state.mapPoints;
    List<PassportLocation> locations = state.locations;
    String? error;
    // Mỗi nguồn tải riêng — một nguồn lỗi không làm mất các nguồn còn lại.
    try {
      passport = await repo.getMyPassport();
    } catch (e) {
      error = 'Không tải được hộ chiếu: $e';
    }
    try {
      timeline = await repo.getTimeline();
    } catch (e) {
      error = 'Không tải được timeline: $e';
    }
    try {
      mapPoints = await repo.getMapPoints();
    } catch (e) {
      error = 'Không tải được bản đồ: $e';
    }
    try {
      locations = await repo.getLocationsMap();
    } catch (e) {
      error = 'Không tải được vị trí đã đến: $e';
    }
    state = state.copyWith(
      passport: passport,
      timeline: timeline,
      mapPoints: mapPoints,
      locations: locations,
      isLoading: false,
      error: error,
    );
  }
}

final passportProvider =
    NotifierProvider<PassportNotifier, PassportState>(PassportNotifier.new);
