import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../events/data/events_models.dart';
import '../data/public_catalog_repository.dart';

/// State danh mục công khai (`/public/hotels`, `/public/events`).
class PublicCatalogState {
  const PublicCatalogState({
    this.hotels = const [],
    this.events = const [],
    this.isLoading = false,
    this.error,
  });

  final List<PublicHotel> hotels;
  final List<EventItem> events;
  final bool isLoading;
  final String? error;

  PublicCatalogState copyWith({
    List<PublicHotel>? hotels,
    List<EventItem>? events,
    bool? isLoading,
    String? error,
  }) => PublicCatalogState(
    hotels: hotels ?? this.hotels,
    events: events ?? this.events,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class PublicCatalogNotifier extends Notifier<PublicCatalogState> {
  @override
  PublicCatalogState build() {
    Future.microtask(loadAll);
    return const PublicCatalogState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(publicCatalogRepositoryProvider);
    List<PublicHotel> hotels = state.hotels;
    List<EventItem> events = state.events;
    String? error;
    try {
      hotels = await repo.getPublicHotels();
    } catch (e) {
      error = 'Không tải được khách sạn: $e';
    }
    try {
      events = await repo.getPublicEvents();
    } catch (e) {
      error = 'Không tải được sự kiện công khai: $e';
    }
    state = state.copyWith(
      hotels: hotels,
      events: events,
      isLoading: false,
      error: error,
    );
  }
}

final publicCatalogProvider =
    NotifierProvider<PublicCatalogNotifier, PublicCatalogState>(
      PublicCatalogNotifier.new,
    );
