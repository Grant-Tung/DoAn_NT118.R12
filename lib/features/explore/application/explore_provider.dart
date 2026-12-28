import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/storage/local_demo_store.dart';
import '../../profile/application/profile_provider.dart';
import '../../saved_items/application/saved_items_provider.dart';
import '../data/explore_models.dart';
import '../data/explore_repository.dart';
import '../data/mock_catalog.dart';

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

  /// Đọc các id đã tim/lưu trong LocalDemoStore để đồng bộ biểu tượng
  /// tim trên cả bản offline lẫn bản nối server thật.
  Future<Set<String>> _readLocalSavedIds() async {
    final entries = await LocalDemoStore().readList(LocalDemoStore.savedKey);
    return {
      for (final e in entries)
        if (e['id'] is String && (e['id'] as String).isNotEmpty)
          e['id'] as String,
    };
  }

  /// Trộn danh sách địa điểm từ server với MockCatalog theo thành phố
  /// (khử trùng theo id và tên chuẩn hóa) để bản đồ luôn đủ gợi ý
  /// Điểm tham quan, đồng thời gắn trạng thái đã lưu từ LocalDemoStore.
  List<PlaceSummary> _mergePlacesWithCatalog(
    List<PlaceSummary> remotePlaces,
    String city,
    Set<String> localSavedIds, {
    String query = '',
  }) {
    final q = query.trim().toLowerCase();
    final catalog = MockCatalog.placesByCity(city).where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          (p.originalName?.toLowerCase().contains(q) ?? false) ||
          p.address.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    });
    final result = <PlaceSummary>[];
    final seenIds = <String>{};
    final seenNames = <String>{};
    String norm(String s) => s.trim().toLowerCase();

    for (final p in remotePlaces) {
      if (seenIds.add(p.id)) {
        seenNames.add(norm(p.name));
        if (p.originalName != null) seenNames.add(norm(p.originalName!));
        result.add(
          localSavedIds.contains(p.id) ? p.copyWith(isSaved: true) : p,
        );
      }
    }
    for (final p in catalog) {
      final nameKey = norm(p.name);
      final origKey = p.originalName != null ? norm(p.originalName!) : '';
      if (seenIds.contains(p.id) ||
          seenNames.contains(nameKey) ||
          (origKey.isNotEmpty && seenNames.contains(origKey))) {
        continue;
      }
      seenIds.add(p.id);
      seenNames.add(nameKey);
      result.add(
        localSavedIds.contains(p.id) ? p.copyWith(isSaved: true) : p,
      );
    }
    return result;
  }

  /// Trộn danh sách quán ăn từ server với MockCatalog theo thành phố:
  /// các món server seed thường thiếu lat/lng và tags (Ăn đêm/Cà phê)
  /// nên cần bổ sung danh sách chuẩn từ MockCatalog để các chip lọc
  /// Quán ăn / Ăn đêm / Cà phê luôn có nhiều gợi ý có tọa độ thật.
  List<FoodItem> _mergeFoodsWithCatalog(
    List<FoodItem> remoteFoods,
    String city,
  ) {
    final catalog = MockCatalog.foodsByCity(city);
    final result = <FoodItem>[];
    final seenIds = <String>{};
    final seenNames = <String>{};
    String norm(String s) => s.trim().toLowerCase();

    for (final f in remoteFoods) {
      if (f.lat == 0 && f.lng == 0) continue;
      if (seenIds.add(f.id)) {
        seenNames.add(norm(f.name));
        result.add(f);
      }
    }
    for (final f in catalog) {
      if (seenIds.contains(f.id) || seenNames.contains(norm(f.name))) continue;
      seenIds.add(f.id);
      seenNames.add(norm(f.name));
      result.add(f);
    }
    return result;
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true);
    final repo = ref.read(exploreRepositoryProvider);
    final localSavedIds = await _readLocalSavedIds();
    try {
      final results = await Future.wait([
        repo.getPlaces(city: state.selectedCity, query: state.searchQuery),
        repo.getFoods(city: state.selectedCity),
        repo.getWeather(state.selectedCity),
        repo.getCityStories(),
        repo.getFriendPins(),
      ]);
      final rawPlaces = results[0] as List<PlaceSummary>;
      final rawFoods = results[1] as List<FoodItem>;
      final places = _mergePlacesWithCatalog(
        rawPlaces,
        state.selectedCity,
        localSavedIds,
        query: state.searchQuery,
      );
      final foods = _mergeFoodsWithCatalog(rawFoods, state.selectedCity);
      if (places.isEmpty && foods.isEmpty) {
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
    final localSavedIds = await _readLocalSavedIds();
    try {
      final results = await Future.wait([
        mock.getPlaces(city: state.selectedCity, query: state.searchQuery),
        mock.getFoods(city: state.selectedCity),
        mock.getWeather(state.selectedCity),
        mock.getCityStories(),
        mock.getFriendPins(),
      ]);
      if (!ref.mounted) return;
      final places = (results[0] as List<PlaceSummary>)
          .map((p) => localSavedIds.contains(p.id) ? p.copyWith(isSaved: true) : p)
          .toList();
      state = state.copyWith(
        places: places,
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
      orElse: () => MockCatalog.placeById(placeId),
    );
    final localSavedIds = await _readLocalSavedIds();
    final wasSaved = (current?.isSaved ?? false) || localSavedIds.contains(placeId);
    final nextSaved = !wasSaved;
    state = state.copyWith(
      places: state.places
          .map((p) => p.id == placeId ? p.copyWith(isSaved: nextSaved) : p)
          .toList(),
    );
    final store = LocalDemoStore();
    if (nextSaved) {
      await store.upsert(LocalDemoStore.savedKey, {
        'id': placeId,
        'kind': 'place',
        'name': current?.name ?? '',
        'city': current?.city ?? state.selectedCity,
        'image': current?.image ?? '',
      });
    } else {
      await store.removeById(LocalDemoStore.savedKey, placeId);
    }
    ref.invalidate(savedItemsProvider);
    ref.invalidate(savedPlacesProvider);
    try {
      await ref
          .read(exploreRepositoryProvider)
          .toggleSavePlace(placeId, currentlySaved: wasSaved);
    } catch (_) {
      // Giữ trạng thái đã lưu cục bộ kể cả khi server không có id
      // catalog hoặc đang mất mạng.
    }
  }
}

final exploreProvider = NotifierProvider<ExploreNotifier, ExploreState>(
  ExploreNotifier.new,
);
