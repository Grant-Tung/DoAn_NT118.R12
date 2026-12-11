import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/events/data/events_repository.dart';
import 'package:travelplanner/features/explore/data/explore_models.dart';
import 'package:travelplanner/features/explore/data/explore_repository.dart';
import 'package:travelplanner/features/explore/data/mock_catalog.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_repository.dart';
import 'package:travelplanner/features/marketplace/data/public_catalog_repository.dart';
import 'package:travelplanner/features/search/data/search_repository.dart';

/// Task 5 (phần dữ liệu): MockCatalog là nguồn dữ liệu mẫu duy nhất —
/// đủ số lượng từng thành phố/loại, id duy nhất, ảnh asset tồn tại,
/// không 2 ảnh giống nhau đứng cạnh nhau, và mọi mock repository
/// trả cùng id với catalog.
void main() {
  // Số lượng tối thiểu: places/foods/events/tours/hotels.
  const minimums = <String, Map<String, int>>{
    'Hà Nội': {'places': 10, 'foods': 7, 'events': 3, 'tours': 2, 'hotels': 2},
    'Huế': {'places': 9, 'foods': 6, 'events': 2, 'tours': 2, 'hotels': 2},
    'Đà Lạt': {'places': 9, 'foods': 6, 'events': 3, 'tours': 2, 'hotels': 2},
  };

  test('số lượng tối thiểu từng thành phố/loại', () {
    expect(MockCatalog.cities, ['Hà Nội', 'Huế', 'Đà Lạt']);
    for (final city in MockCatalog.cities) {
      final counts = MockCatalog.countsByCity(city);
      for (final kind in minimums[city]!.keys) {
        expect(
          counts[kind],
          greaterThanOrEqualTo(minimums[city]![kind]!),
          reason: '$city/$kind chỉ có ${counts[kind]}',
        );
      }
    }
  });

  test('id duy nhất toàn catalog', () {
    final ids = <String>[
      ...MockCatalog.places.map((p) => p.id),
      ...MockCatalog.foods.map((f) => f.id),
      ...MockCatalog.events.map((e) => e.id),
      ...MockCatalog.marketplaceItems.map((m) => m.id),
    ];
    expect(ids.toSet().length, ids.length, reason: 'id trùng: $ids');
  });

  test('mọi ảnh là asset tồn tại trên đĩa', () {
    final images = <String>{
      ...MockCatalog.places.map((p) => p.image),
      ...MockCatalog.places.expand((p) => p.gallery),
      ...MockCatalog.foods.map((f) => f.image),
      ...MockCatalog.marketplaceItems.map((m) => m.image),
    };
    for (final image in images) {
      expect(image, startsWith('assets/'), reason: image);
      expect(File(image).existsSync(), isTrue, reason: 'thiếu asset $image');
    }
  });

  test(
    'không 2 ảnh giống nhau cạnh nhau trong places/foods từng thành phố',
    () {
      for (final city in MockCatalog.cities) {
        final placeImages = MockCatalog.placesByCity(city)
            .map((p) => p.image)
            .toList();
        final foodImages = MockCatalog.foodsByCity(city)
            .map((f) => f.image)
            .toList();
        for (final images in [placeImages, foodImages]) {
          for (var i = 1; i < images.length; i++) {
            expect(
              images[i],
              isNot(images[i - 1]),
              reason: '$city: ảnh ${images[i]} lặp cạnh nhau ở vị trí $i',
            );
          }
        }
      }
    },
  );

  test('mỗi thành phố chính có >=2 quán Ăn đêm và >=1 quán Cà phê, '
      'quán nào cũng đủ field mới', () {
    for (final city in MockCatalog.cities) {
      final foods = MockCatalog.foodsByCity(city);
      expect(
        foods.where((f) => f.tags.contains('Ăn đêm')).length,
        greaterThanOrEqualTo(2),
        reason: '$city thiếu quán Ăn đêm',
      );
      expect(
        foods.where((f) => f.tags.contains('Cà phê')).length,
        greaterThanOrEqualTo(1),
        reason: '$city thiếu quán Cà phê',
      );
    }
    for (final food in MockCatalog.foods) {
      expect(food.tags, isNotEmpty, reason: food.id);
      expect(food.address, isNotEmpty, reason: food.id);
      expect(food.openHours, isNotEmpty, reason: food.id);
      expect(food.openLabel, isNotEmpty, reason: food.id);
      expect(food.distanceKm, greaterThan(0), reason: food.id);
      expect(food.priceMinVnd, greaterThan(0), reason: food.id);
      expect(
        food.priceMaxVnd,
        greaterThanOrEqualTo(food.priceMinVnd),
        reason: food.id,
      );
      expect(food.lat, isNot(0), reason: food.id);
      expect(food.lng, isNot(0), reason: food.id);
      expect(food.menuItems.length, inInclusiveRange(3, 4), reason: food.id);
      expect(food.isSaved, isFalse, reason: food.id);
    }
  });

  test('events: placeId resolve được, có attendeeCount, chưa qua', () {
    final now = DateTime.now();
    for (final event in MockCatalog.events) {
      expect(event.placeId, isNotNull, reason: event.id);
      final place = MockCatalog.placeById(event.placeId!);
      expect(place, isNotNull, reason: '${event.id} -> ${event.placeId}');
      expect(place!.city, event.city, reason: event.id);
      expect(event.attendeeCount, isNotNull, reason: event.id);
      expect(event.attendeeCount, greaterThan(0), reason: event.id);
      expect(event.endTime.isAfter(now), isTrue, reason: event.id);
      expect(event.endTime.isAfter(event.startTime), isTrue, reason: event.id);
    }
    // Id + title gốc giữ nguyên.
    final byId = {for (final e in MockCatalog.events) e.id: e};
    expect(byId['ev_mock_1']!.title, 'Chạy bộ quanh Hồ Gươm sáng thứ 7');
    expect(byId['ev_mock_2']!.title, 'Chợ đêm Đà Lạt — săn đồ len');
  });

  test(
    'tours type Hoạt động, hotels type Khách sạn, catalog = tours+hotels+2',
    () {
      expect(MockCatalog.tours.every((t) => t.type == 'Hoạt động'), isTrue);
      expect(MockCatalog.hotels.every((h) => h.type == 'Khách sạn'), isTrue);
      // marketplaceItems = tours + hotels + mk_5 + mk_6, xếp theo số id
      // (mk_1..mk_6 gốc đứng đầu như catalog cũ).
      expect(MockCatalog.marketplaceItems.map((m) => m.id).toSet(), {
        ...MockCatalog.tours.map((t) => t.id),
        ...MockCatalog.hotels.map((h) => h.id),
        'mk_5',
        'mk_6',
      });
      expect(MockCatalog.marketplaceItems.map((m) => m.id).toList(), [
        for (var i = 1; i <= 14; i++) 'mk_$i',
      ]);
    },
  );

  test('placeById/foodById tra được và trả null khi không có', () {
    expect(MockCatalog.placeById('p_hanoi_1')!.name, 'Hoan Kiem Lake');
    expect(MockCatalog.foodById('f_hn_5')!.name, 'Cà phê trứng Giảng');
    expect(MockCatalog.placeById('khong_co'), isNull);
    expect(MockCatalog.foodById('khong_co'), isNull);
  });

  test('FoodItem.fromJson đọc field mới + copyWith isSaved', () {
    final food = FoodItem.fromJson({
      'id': 'f_x',
      'name': 'Quán X',
      'city': 'Huế',
      'tags': ['Ăn đêm'],
      'address': '1 Lê Lợi, Huế',
      'openHours': '17:00 - 02:00',
      'openLabel': 'Mở đến 02:00',
      'distanceKm': 1.5,
      'priceMinVnd': 30000,
      'priceMaxVnd': 60000,
      'lat': 16.46,
      'lng': 107.59,
      'menuItems': [
        {'name': 'Món A', 'priceVnd': 40000},
      ],
      'isSaved': true,
    });
    expect(food.tags, ['Ăn đêm']);
    expect(food.address, '1 Lê Lợi, Huế');
    expect(food.openHours, '17:00 - 02:00');
    expect(food.openLabel, 'Mở đến 02:00');
    expect(food.distanceKm, 1.5);
    expect(food.priceMinVnd, 30000);
    expect(food.priceMaxVnd, 60000);
    expect(food.menuItems.single.name, 'Món A');
    expect(food.menuItems.single.priceVnd, 40000);
    expect(food.isSaved, isTrue);
    expect(food.copyWith(isSaved: false).isSaved, isFalse);
    expect(food.copyWith(isSaved: false).tags, ['Ăn đêm']);
  });

  group('mock repository trả cùng id với catalog', () {
    test('explore: getPlaces/getFoods', () async {
      final repo = MockExploreRepository();
      final places = await repo.getPlaces();
      expect(
        places.map((p) => p.id).toList(),
        MockCatalog.places.map((p) => p.id).toList(),
      );
      for (final city in MockCatalog.cities) {
        final cityPlaces = await repo.getPlaces(city: city);
        expect(
          cityPlaces.map((p) => p.id).toList(),
          MockCatalog.placesByCity(city).map((p) => p.id).toList(),
        );
        final cityFoods = await repo.getFoods(city: city);
        expect(
          cityFoods.map((f) => f.id).toList(),
          MockCatalog.foodsByCity(city).map((f) => f.id).toList(),
        );
      }
      // Hành vi cũ: thành phố lạ -> trả toàn bộ foods.
      final unknown = await repo.getFoods(city: 'Thành phố lạ');
      expect(unknown.length, MockCatalog.foods.length);
      // Query lọc như cũ.
      final queried = await repo.getPlaces(query: 'Hoan Kiem');
      expect(queried.map((p) => p.id), contains('p_hanoi_1'));
    });

    test('events: listEvents seed từ catalog, createEvent chèn đầu', () async {
      final repo = MockEventsRepository();
      final events = await repo.listEvents();
      expect(
        events.map((e) => e.id).toList(),
        MockCatalog.events.map((e) => e.id).toList(),
      );
      final hue = await repo.listEvents(city: 'Huế');
      expect(
        hue.map((e) => e.id).toList(),
        MockCatalog.eventsByCity('Huế').map((e) => e.id).toList(),
      );
      final created = await repo.createEvent(
        title: 'Sự kiện mới',
        description: 'Mô tả',
        city: 'Hà Nội',
        startTime: DateTime.now().add(const Duration(days: 1)),
        endTime: DateTime.now().add(const Duration(days: 1, hours: 2)),
      );
      final after = await repo.listEvents();
      expect(after.first.id, created.id);
      expect(after.length, events.length + 1);
    });

    test('marketplace + public catalog', () async {
      final catalog = await MockMarketplaceRepository().getCatalog();
      expect(
        catalog.map((m) => m.id).toList(),
        MockCatalog.marketplaceItems.map((m) => m.id).toList(),
      );

      final publicRepo = MockPublicCatalogRepository();
      final hotels = await publicRepo.getPublicHotels();
      expect(
        hotels.map((h) => h.id).toList(),
        MockCatalog.hotels.map((h) => h.id).toList(),
      );
      for (final hotel in hotels) {
        final source = MockCatalog.hotels.firstWhere((h) => h.id == hotel.id);
        expect(hotel.name, source.title);
        expect(hotel.city, source.city);
        expect(hotel.priceMinor, source.priceVnd);
        expect(hotel.imageUrl, source.image);
      }
      final events = await publicRepo.getPublicEvents();
      expect(
        events.map((e) => e.id).toList(),
        MockCatalog.events.map((e) => e.id).toList(),
      );
    });

    test('searchAll tìm thấy địa điểm + món ăn theo tên thành phố', () async {
      final repo = MockSearchRepository();
      for (final city in MockCatalog.cities) {
        final results = await repo.searchAll(city);
        expect(
          results.places.map((p) => p.id),
          containsAll(MockCatalog.placesByCity(city).map((p) => p.id)),
          reason: 'places $city',
        );
        expect(
          results.foods.map((f) => f.id),
          containsAll(MockCatalog.foodsByCity(city).map((f) => f.id)),
          reason: 'foods $city',
        );
      }
      // Users vẫn như cũ.
      final users = await repo.searchAll('kim');
      expect(users.users.map((u) => u.id), contains('u_mock_1'));
    });
  });
}
