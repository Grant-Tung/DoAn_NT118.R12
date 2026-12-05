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
    final results = await Future.wait([
      repo.getPlaces(city: state.selectedCity, query: state.searchQuery),
      repo.getFoods(city: state.selectedCity),
      repo.getWeather(state.selectedCity),
      repo.getCityStories(),
      repo.getFriendPins(),
    ]);
    state = state.copyWith(
      places: results[0] as List<PlaceSummary>,
      foods: results[1] as List<FoodItem>,
      weather: results[2] as CityWeather,
      stories: results[3] as List<CityStoryGroup>,
      friendPins: results[4] as List<FriendMapPin>,
      isLoading: false,
    );
  }

  Future<void> selectCity(String city) async {
    state = state.copyWith(selectedCity: city);
    await load();
  }

  Future<void> setSearchQuery(String query) async {
    state = state.copyWith(searchQuery: query);
    final places = await ref
        .read(exploreRepositoryProvider)
        .getPlaces(city: state.selectedCity, query: query);
    state = state.copyWith(places: places);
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
