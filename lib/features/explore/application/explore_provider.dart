import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/explore_models.dart';
import '../data/explore_repository.dart';

class ExploreState {
  const ExploreState({
    this.selectedCity = 'Hà Nội',
    this.searchQuery = '',
    this.places = const [],
    this.foods = const [],
    this.weather,
    this.stories = const [],
    this.friendPins = const [],
    this.isLoading = false,
  });

  final String selectedCity;
  final String searchQuery;
  final List<PlaceSummary> places;
  final List<FoodItem> foods;
  final CityWeather? weather;
  final List<CityStoryGroup> stories;
  final List<FriendMapPin> friendPins;
  final bool isLoading;

  ExploreState copyWith({
    String? selectedCity,
    String? searchQuery,
    List<PlaceSummary>? places,
    List<FoodItem>? foods,
    CityWeather? weather,
    List<CityStoryGroup>? stories,
    List<FriendMapPin>? friendPins,
    bool? isLoading,
  }) => ExploreState(
    selectedCity: selectedCity ?? this.selectedCity,
    searchQuery: searchQuery ?? this.searchQuery,
    places: places ?? this.places,
    foods: foods ?? this.foods,
    weather: weather ?? this.weather,
    stories: stories ?? this.stories,
    friendPins: friendPins ?? this.friendPins,
    isLoading: isLoading ?? this.isLoading,
  );
}

class ExploreNotifier extends Notifier<ExploreState> {
  @override
  ExploreState build() {
    Future.microtask(load);
    return const ExploreState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true);
    final repo = ref.read(exploreRepositoryProvider);
    try {
      final results = await Future.wait([
        repo.getPlaces(city: state.selectedCity, query: state.searchQuery),
        repo.getFoods(city: state.selectedCity),
        repo.getWeather(state.selectedCity),
        repo.getCityStories(),
        repo.getFriendPins(),
      ]);
      final places = results[0] as List<PlaceSummary>;
      final foods = results[1] as List<FoodItem>;
      // Backend tắt / trả rỗng (vd: mất mạng, DB trống) thì Explore trắng
      // trơn -> fallback toàn bộ sang mock để demo vẫn chạy đầy đủ.
      if (places.isEmpty || foods.isEmpty) {
        await _loadFromMock();
        return;
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        places: places,
        foods: foods,
        weather: results[2] as CityWeather,
        stories: results[3] as List<CityStoryGroup>,
        friendPins: results[4] as List<FriendMapPin>,
        isLoading: false,
      );
    } catch (_) {
      await _loadFromMock();
    }
  }

  /// Nạp toàn bộ dữ liệu từ [MockExploreRepository] (demo offline).
  /// Luôn tắt [ExploreState.isLoading] kể cả khi mock cũng lỗi, để UI
  /// không kẹt ở trạng thái loading.
  Future<void> _loadFromMock() async {
    final mock = MockExploreRepository();
    try {
      final results = await Future.wait([
        mock.getPlaces(city: state.selectedCity, query: state.searchQuery),
        mock.getFoods(city: state.selectedCity),
        mock.getWeather(state.selectedCity),
        mock.getCityStories(),
        mock.getFriendPins(),
      ]);
      if (!ref.mounted) return;
      state = state.copyWith(
        places: results[0] as List<PlaceSummary>,
        foods: results[1] as List<FoodItem>,
        weather: results[2] as CityWeather,
        stories: results[3] as List<CityStoryGroup>,
        friendPins: results[4] as List<FriendMapPin>,
        isLoading: false,
      );
    } catch (_) {
      if (ref.mounted) state = state.copyWith(isLoading: false);
    }
  }

  Future<void> selectCity(String city) async {
    state = state.copyWith(selectedCity: city);
    await load();
  }

  Future<void> setSearchQuery(String query) async {
    state = state.copyWith(searchQuery: query);
    // Đường này không gọi load() mà gọi thẳng getPlaces, nên cũng cần
    // fallback sang mock khi remote lỗi / trả rỗng (backend tắt).
    try {
      final places = await ref
          .read(exploreRepositoryProvider)
          .getPlaces(city: state.selectedCity, query: query);
      if (places.isEmpty) {
        final mockPlaces = await MockExploreRepository().getPlaces(
          city: state.selectedCity,
          query: query,
        );
        if (ref.mounted) state = state.copyWith(places: mockPlaces);
        return;
      }
      if (ref.mounted) state = state.copyWith(places: places);
    } catch (_) {
      final mockPlaces = await MockExploreRepository().getPlaces(
        city: state.selectedCity,
        query: query,
      );
      if (ref.mounted) state = state.copyWith(places: mockPlaces);
    }
  }

  Future<void> toggleSavePlace(String placeId) async {
    final current = state.places.cast<PlaceSummary?>().firstWhere(
      (p) => p?.id == placeId,
      orElse: () => null,
    );
    final wasSaved = current?.isSaved ?? false;
    state = state.copyWith(
      places: state.places
          .map((p) => p.id == placeId ? p.copyWith(isSaved: !p.isSaved) : p)
          .toList(),
    );
    try {
      final saved = await ref
          .read(exploreRepositoryProvider)
          .toggleSavePlace(placeId, currentlySaved: wasSaved);
      state = state.copyWith(
        places: state.places
            .map((p) => p.id == placeId ? p.copyWith(isSaved: saved) : p)
            .toList(),
      );
    } catch (_) {}
  }
}

final exploreProvider = NotifierProvider<ExploreNotifier, ExploreState>(
  ExploreNotifier.new,
);
