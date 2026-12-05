import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/public_trips_repository.dart';

/// State trip công khai tìm kiếm + trip của người đang theo dõi
/// (`/public/trips/search`, `/trips/following`).
///
/// WIRING (chưa áp dụng): màn Tìm kiếm (`lib/features/search/**`) và
/// tab Bạn bè trên Feed (`lib/features/feed/presentation/*`) thuộc agent
/// khác nên chưa nối UI — khi được phép:
/// - Tìm kiếm: thêm tab "Chuyến đi" gọi
///   `ref.read(publicTripsProvider.notifier).search(query)`.
/// - Feed Bạn bè: hiển thị `state.followingTrips` (trip của người đang
///   theo dõi) qua `ref.watch(publicTripsProvider)`.
class PublicTripsState {
  const PublicTripsState({
    this.searchResults = const [],
    this.followingTrips = const [],
    this.isLoading = false,
    this.error,
  });

  final List<PublicTripSummary> searchResults;
  final List<PublicTripSummary> followingTrips;
  final bool isLoading;
  final String? error;

  PublicTripsState copyWith({
    List<PublicTripSummary>? searchResults,
    List<PublicTripSummary>? followingTrips,
    bool? isLoading,
    String? error,
  }) => PublicTripsState(
    searchResults: searchResults ?? this.searchResults,
    followingTrips: followingTrips ?? this.followingTrips,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class PublicTripsNotifier extends Notifier<PublicTripsState> {
  @override
  PublicTripsState build() {
    Future.microtask(loadFollowingTrips);
    return const PublicTripsState(isLoading: true);
  }

  Future<void> loadFollowingTrips() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final trips = await ref
          .read(publicTripsRepositoryProvider)
          .getFollowingTrips();
      state = state.copyWith(followingTrips: trips, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được chuyến đi đang theo dõi: $e',
      );
    }
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      state = state.copyWith(searchResults: const []);
      return;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      final results = await ref
          .read(publicTripsRepositoryProvider)
          .searchPublicTrips(query.trim());
      state = state.copyWith(searchResults: results, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tìm được chuyến đi: $e',
      );
    }
  }
}

final publicTripsProvider =
    NotifierProvider<PublicTripsNotifier, PublicTripsState>(
      PublicTripsNotifier.new,
    );
