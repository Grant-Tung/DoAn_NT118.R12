import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/offline/offline_cache.dart';
import '../../../shared/widgets/app_images.dart';
import 'explore_models.dart';

abstract interface class ExploreRepository {
  Future<List<PlaceSummary>> getPlaces({String? city, String? query});
  Future<bool> toggleSavePlace(String placeId, {required bool currentlySaved});
  Future<List<FoodItem>> getFoods({String? city});
  Future<CityWeather> getWeather(String city);
  Future<List<CityStoryGroup>> getCityStories();
  Future<List<FriendMapPin>> getFriendPins();
}

class MockExploreRepository implements ExploreRepository {
  static const _img = 'assets/images/placeholders';

  static const _places = [
    PlaceSummary(
      id: 'p_hanoi_1',
      name: 'Hoan Kiem Lake',
      originalName: 'Hồ Hoàn Kiếm',
      city: 'Hà Nội',
      category: 'Thiên nhiên',
      address: 'Hoan Kiem, Ha Noi, Vietnam',
      rating: 4.7,
      reviewCount: 12641,
      lat: 21.0285,
      lng: 105.8542,
      openHours: 'Cả ngày',
      description: 'In 1428, with the Ming army driven out, Emperor Lê Lợi went boating on the lake, then still called Lục Thủy, the Green Water. A golden turtle rose to the surface: the Turtle God, asking on the Dragon King\'s behalf for the magic sword that had won the war. Lê Lợi gave it back, and the lake became Hoàn Kiếm, the Lake of the Returned Sword. The legend once had a living body. For centuries giant softshell turtles lived here, called Cụ Rùa, great-grandfather turtle, by Hanoians, who took every sighting as a good omen.',
      accentColor: Color(0xFF10A3FE),
      image: AppImages.hanoiLake,
      gallery: const [
        AppImages.hanoiLake,
        AppImages.hanoiOld,
        AppImages.hanoiTrainStreet,
      ],
      itineraryCount: 154,
    ),
    PlaceSummary(
      id: 'p_hanoi_2',
      name: 'Nhà Thờ Lớn Hà Nội',
      city: 'Hà Nội',
      category: 'Tham quan',
      address: '1 P. Nhà Thờ, Phường, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      rating: 4.6,
      reviewCount: 7586,
      lat: 21.0288,
      lng: 105.8490,
      openHours: '05:00 - 20:00',
      description: 'Kiến trúc Gothic cổ kính, điểm hẹn trà chanh và check-in quen thuộc.',
      accentColor: Color(0xFF6366F1),
      image: '$_img/cathedral.jpg',
      gallery: const [
        '$_img/cathedral.jpg',
        AppImages.hanoiOld,
        AppImages.hanoiLake,
      ],
      itineraryCount: 98,
    ),
    PlaceSummary(
      id: 'p_hanoi_3',
      name: 'Lăng Chủ tịch Hồ Chí Minh',
      city: 'Hà Nội',
      category: 'Tham quan',
      address: '1 Hùng Vương, Ba Đình, Hà Nội, Vietnam',
      rating: 4.5,
      reviewCount: 9214,
      lat: 21.0368,
      lng: 105.8347,
      openHours: '07:30 - 10:30',
      description:
          'Quảng trường Ba Đình lịch sử, nghi lễ thượng cờ lúc 06:00 sáng.',
      accentColor: Color(0xFF0DBA66),
      image: '$_img/mausoleum.jpg',
      gallery: const [
        '$_img/mausoleum.jpg',
        AppImages.hanoiLake,
        AppImages.hanoiOld,
      ],
      itineraryCount: 112,
    ),
    PlaceSummary(
      id: 'p_hanoi_4',
      name: 'Phố đường tàu Hà Nội',
      city: 'Hà Nội',
      category: 'Tham quan',
      address: 'Trần Phú, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.6,
      reviewCount: 5210,
      lat: 21.0295,
      lng: 105.8480,
      openHours: 'Cả ngày',
      description: 'Con hẻm nhỏ ôm sát đường ray, quán cafe hai bên, tàu chạy qua vài lần mỗi ngày.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.hanoiTrainStreet,
      gallery: const [
        AppImages.hanoiTrainStreet,
        AppImages.hanoiOld,
        AppImages.hanoiLake,
      ],
      itineraryCount: 76,
    ),
    PlaceSummary(
      id: 'p_dalat_1',
      name: 'Airdream Forest Station',
      city: 'Đà Lạt',
      category: 'Đồ uống',
      address: '07 Trần Quang Diệu, Xuân Hương – Đà Lạt',
      rating: 4.4,
      reviewCount: 130,
      lat: 11.9465,
      lng: 108.4583,
      openHours: '07:00 - 22:00',
      description:
          'Quán cafe giữa rừng thông, không gian mở ngắm hoàng hôn Đà Lạt.',
      accentColor: Color(0xFFF59E0B),
      foodScore: 5.0,
      priceScore: 5.0,
      spaceScore: 5.0,
      serviceScore: 4.8,
      image: '$_img/forest.jpg',
      gallery: const [
        '$_img/forest.jpg',
        AppImages.mountainClouds,
        AppImages.camping,
      ],
      itineraryCount: 42,
    ),
    PlaceSummary(
      id: 'p_dalat_2',
      name: 'Lẩu Gà Hiểm ORIN',
      city: 'Đà Lạt',
      category: 'Nhà hàng',
      address: 'Phường Lâm Viên – Đà Lạt',
      rating: 4.8,
      reviewCount: 412,
      lat: 11.9404,
      lng: 108.4383,
      openHours: '10:00 - 22:30',
      description: 'Lẩu gà lá é & ớt hiểm cay ấm hợp tiết trời se lạnh.',
      accentColor: Color(0xFFFF3B6B),
      foodScore: 5.0,
      priceScore: 5.0,
      spaceScore: 5.0,
      serviceScore: 5.0,
      image: AppImages.hotpot,
      gallery: const [AppImages.hotpot, AppImages.noodle, AppImages.coffee],
      itineraryCount: 31,
    ),
    PlaceSummary(
      id: 'p_hue_1',
      name: 'Chùa Thiên Mụ',
      city: 'Huế',
      category: 'Tâm linh',
      address: 'Kim Long, Huế, Vietnam',
      rating: 4.8,
      reviewCount: 5320,
      lat: 16.4536,
      lng: 107.5449,
      openHours: '06:00 - 18:00',
      description:
          'Ngôi chùa cổ bên dòng sông Hương với tháp Phước Duyên 7 tầng.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.hueTemple,
      gallery: const [
        AppImages.hueTemple,
        AppImages.hueCitadel,
        AppImages.placeholderHueAerial,
      ],
      itineraryCount: 89,
    ),
    PlaceSummary(
      id: 'p_hue_2',
      name: 'Đại Nội Huế',
      city: 'Huế',
      category: 'Tham quan',
      address: 'Đại Nội, Huế, Vietnam',
      rating: 4.7,
      reviewCount: 8430,
      lat: 16.4695,
      lng: 107.5770,
      openHours: '07:00 - 17:30',
      description:
          'Kinh thành triều Nguyễn: Ngọ Môn, Điện Thái Hòa, Tử Cấm Thành.',
      accentColor: Color(0xFFE5484D),
      image: AppImages.hueCitadel,
      gallery: const [
        AppImages.hueCitadel,
        AppImages.hueTemple,
        AppImages.placeholderHueAerial,
      ],
      itineraryCount: 104,
    ),
    PlaceSummary(
      id: 'p_halong_1',
      name: 'Vịnh Hạ Long',
      city: 'Quảng Ninh',
      category: 'Thiên nhiên',
      address: 'Vịnh Hạ Long, Quảng Ninh, Vietnam',
      rating: 4.9,
      reviewCount: 21480,
      lat: 20.9101,
      lng: 107.1839,
      openHours: 'Cả ngày',
      description: 'Hơn 1.600 đảo đá vôi nhô lên từ mặt nước ngọc bích — đi thuyền, chèo kayak qua hang động.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.halong,
      gallery: const [
        AppImages.halong,
        AppImages.halongKayak,
        AppImages.daNangBeach,
      ],
      itineraryCount: 210,
    ),
    PlaceSummary(
      id: 'p_hoian_1',
      name: 'Phố cổ Hội An',
      city: 'Hội An',
      category: 'Tham quan',
      address: 'Phố cổ Hội An, Quảng Nam, Vietnam',
      rating: 4.9,
      reviewCount: 18920,
      lat: 15.8801,
      lng: 108.3380,
      openHours: 'Cả ngày',
      description: 'Đèn lồng rực rỡ, nhà cổ vàng, phố đi bộ ven sông Hoài — đẹp nhất lúc hoàng hôn.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.hoiAnLanterns,
      gallery: const [
        AppImages.hoiAnLanterns,
        AppImages.hoiAnTown,
        AppImages.aoDai,
      ],
      itineraryCount: 187,
    ),
    PlaceSummary(
      id: 'p_danang_1',
      name: 'Cầu Vàng Bà Nà',
      city: 'Đà Nẵng',
      category: 'Tham quan',
      address: 'Bà Nà Hills, Đà Nẵng, Vietnam',
      rating: 4.8,
      reviewCount: 15670,
      lat: 15.9949,
      lng: 107.9967,
      openHours: '07:00 - 22:00',
      description: 'Cây cầu vàng được đôi bàn tay đá khổng lồ nâng đỡ giữa mây núi Bà Nà.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.goldenBridge,
      gallery: const [
        AppImages.goldenBridge,
        AppImages.daNangBeach,
        AppImages.resortPool,
      ],
      itineraryCount: 143,
    ),
    PlaceSummary(
      id: 'p_sapa_1',
      name: 'Ruộng bậc thang Sa Pa',
      city: 'Sa Pa',
      category: 'Thiên nhiên',
      address: 'Sa Pa, Lào Cai, Vietnam',
      rating: 4.8,
      reviewCount: 9840,
      lat: 22.3364,
      lng: 103.8438,
      openHours: 'Cả ngày',
      description:
          'Thung lũng Mường Hoa xanh mướt mùa lúa non, vàng óng mùa lúa chín.',
      accentColor: Color(0xFF22A06B),
      image: AppImages.saPaTerraces,
      gallery: const [
        AppImages.saPaTerraces,
        AppImages.mountainClouds,
        AppImages.haGiang,
      ],
      itineraryCount: 128,
    ),
    PlaceSummary(
      id: 'p_ninhbinh_1',
      name: 'Tràng An, Ninh Bình',
      city: 'Ninh Bình',
      category: 'Thiên nhiên',
      address: 'Tràng An, Ninh Bình, Vietnam',
      rating: 4.8,
      reviewCount: 11230,
      lat: 20.2528,
      lng: 105.9230,
      openHours: '07:00 - 17:00',
      description: 'Ngồi thuyền nan len qua hang động giữa núi đá vôi — "Hạ Long trên cạn".',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.ninhBinh,
      gallery: const [
        AppImages.ninhBinh,
        AppImages.halongKayak,
        AppImages.banGioc,
      ],
      itineraryCount: 96,
    ),
  ];

  static const _foods = [
    FoodItem(
      id: 'f_hn_1',
      name: 'Kem Tràng Tiền',
      city: 'Hà Nội',
      placeName: '44 Tràng Tiền, Hoàn Kiếm, Hà Nội 100000, Vietnam',
      rating: 4.4,
      reviewCount: 12542,
      ingredients: ['Sữa tươi', 'Cốm xanh', 'Đậu xanh', 'Ốc quế giòn'],
      howToEat: 'Ăn đứng ngay tại sảnh hoặc vừa đi bộ quanh Hồ Gươm.',
      regionalVariant: 'Vị cốm & sữa dừa đặc trưng Hà Nội từ năm 1958.',
      accentColor: Color(0xFF10A3FE),
      image: '$_img/street_food.jpg',
    ),
    FoodItem(
      id: 'f_hn_2',
      name: 'Bún chả 74 Hàng Quạt',
      city: 'Hà Nội',
      placeName: '74 P. Hàng Quạt, Phố cổ Hà Nội, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.3,
      reviewCount: 681,
      ingredients: [
        'Thịt ba chỉ nướng than hoa',
        'Chả băm',
        'Bún rối',
        'Nước mắm chua ngọt',
      ],
      howToEat: 'Chấm bún và rau sống vào bát nước chấm ấm kèm đu đủ ngâm.',
      regionalVariant: 'Chả nướng xém cạnh đậm vị Bắc.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.bunCha,
    ),
    FoodItem(
      id: 'f_hn_3',
      name: 'Phở Cồ Thăng Long',
      city: 'Hà Nội',
      placeName: '7 P. Mã Mây, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.5,
      reviewCount: 3208,
      ingredients: [
        'Bánh phở tươi',
        'Thịt bò tái chín',
        'Nước dùng xương hầm',
        'Hành hoa',
      ],
      howToEat: 'Thêm chút dấm tỏi, tương ớt và quẩy nóng.',
      regionalVariant: 'Phở Bắc nước trong, ngọt thanh xương ống.',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.pho,
    ),
    FoodItem(
      id: 'f_hue_1',
      name: 'Bánh bèo – Nậm – Lọc',
      city: 'Huế',
      placeName: 'Quán Hương – Huế',
      rating: 4.7,
      reviewCount: 940,
      ingredients: ['Bột gạo', 'Tôm cháy', 'Tóp mỡ', 'Nước mắm ớt xanh'],
      howToEat: 'Chan nước mắm ngọt vừa, thêm ớt xanh Huế.',
      regionalVariant: 'Bánh nhỏ thanh tao kiểu cung đình Huế.',
      accentColor: Color(0xFFFF3B6B),
      image: AppImages.noodle,
    ),
    FoodItem(
      id: 'f_hn_4',
      name: 'Bánh mì pate',
      city: 'Hà Nội',
      placeName: 'Bánh mì Phố, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.6,
      reviewCount: 5210,
      ingredients: [
        'Bánh mì giòn',
        'Pate gan',
        'Thịt nguội',
        'Dưa góp',
        'Rau mùi',
      ],
      howToEat: 'Ăn nóng ngay khi vừa kẹp xong, thêm tương ớt.',
      regionalVariant: 'Vỏ giòn ruột xốp, pate béo kiểu Hà Nội.',
      accentColor: Color(0xFFE5484D),
      image: AppImages.banhMi,
    ),
    FoodItem(
      id: 'f_hn_5',
      name: 'Cà phê trứng Giảng',
      city: 'Hà Nội',
      placeName: '39 Nguyễn Hữu Huân, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.7,
      reviewCount: 8930,
      ingredients: ['Cà phê phin', 'Lòng đỏ trứng', 'Sữa đặc', 'Bơ'],
      howToEat: 'Khuấy nhẹ lớp kem trứng rồi nhấp từng ngụm nhỏ.',
      regionalVariant: 'Món cà phê trứng ra đời từ năm 1946.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.coffee,
    ),
    FoodItem(
      id: 'f_dn_1',
      name: 'Hải sản Đà Nẵng',
      city: 'Đà Nẵng',
      placeName: 'Chợ hải sản Thọ Quang, Đà Nẵng, Vietnam',
      rating: 4.6,
      reviewCount: 2140,
      ingredients: ['Vẹm xanh', 'Mỡ hành', 'Đậu phộng', 'Tôm sú', 'Mực tươi'],
      howToEat: 'Nướng mỡ hành, chấm muối tiêu chanh.',
      regionalVariant: 'Hải sản tươi đánh bắt trong ngày.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.seafood,
    ),
    FoodItem(
      id: 'f_dl_1',
      name: 'Chợ Đà Lạt',
      city: 'Đà Lạt',
      placeName: 'Chợ Đà Lạt, Nguyễn Thị Minh Khai, Đà Lạt, Vietnam',
      rating: 4.5,
      reviewCount: 3120,
      ingredients: ['Dâu tây', 'Bơ sáp', 'Atiso', 'Rau củ ôn đới'],
      howToEat: 'Đi chợ sớm, mua dâu và bơ mang về làm quà.',
      regionalVariant: 'Nông sản cao nguyên tươi mỗi sáng.',
      accentColor: Color(0xFF22A06B),
      image: AppImages.market,
    ),
  ];

  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    return _places.where((p) {
      final matchCity = city == null || city == 'Tất cả' || p.city == city;
      final q = query?.trim().toLowerCase() ?? '';
      final matchQ =
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          (p.originalName?.toLowerCase().contains(q) ?? false) ||
          p.address.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
      return matchCity && matchQ;
    }).toList();
  }

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async => !currentlySaved;

  @override
  Future<List<FoodItem>> getFoods({String? city}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (city == null || city == 'Tất cả') return _foods;
    final filtered = _foods.where((f) => f.city == city).toList();
    return filtered.isEmpty ? _foods : filtered;
  }

  @override
  Future<CityWeather> getWeather(String city) async {
    return switch (city) {
      'Đà Lạt' => const CityWeather(
        city: 'Đà Lạt',
        tempC: 18,
        feelsLikeC: 17,
        condition: 'Se lạnh, nhiều mây',
        humidity: 82,
        windKmh: 11,
        aqiLabel: 'Tốt (AQI 22)',
      ),
      'Huế' => const CityWeather(
        city: 'Huế',
        tempC: 27,
        feelsLikeC: 29,
        condition: 'Nắng nhẹ',
        humidity: 74,
        windKmh: 14,
        aqiLabel: 'Tốt (AQI 31)',
      ),
      _ => CityWeather(
        city: city,
        tempC: 24,
        feelsLikeC: 25,
        condition: 'Trời quang, dễ chịu',
        humidity: 68,
        windKmh: 12,
        aqiLabel: 'Khá (AQI 48)',
      ),
    };
  }

  @override
  Future<List<CityStoryGroup>> getCityStories() async => const [
    CityStoryGroup(
      id: 'st_hn',
      city: 'Hà Nội',
      highlight: 'Phố cổ đêm',
      color: Color(0xFF10A3FE),
    ),
    CityStoryGroup(
      id: 'st_ha',
      city: 'Hội An',
      highlight: 'Đèn lồng 2026',
      color: Color(0xFFF59E0B),
    ),
    CityStoryGroup(
      id: 'st_dl',
      city: 'Đà Lạt',
      highlight: 'Săn mây sớm',
      color: Color(0xFF0DBA66),
    ),
    CityStoryGroup(
      id: 'st_hue',
      city: 'Huế',
      highlight: 'Sông Hương',
      color: Color(0xFFFF3B6B),
      viewed: true,
    ),
  ];

  @override
  Future<List<FriendMapPin>> getFriendPins() async => const [
    FriendMapPin(
      id: 'fp_1',
      name: 'Nguyễn Thu Hường',
      initials: 'TH',
      placeName: 'Hồ Hoàn Kiếm, Hà Nội',
      tripTitle: 'Cuối cùng cũng đi du lịch chung',
      lat: 21.031,
      lng: 105.852,
      color: Color(0xFFFF3B6B),
    ),
    FriendMapPin(
      id: 'fp_2',
      name: 'Matchaa',
      initials: 'MA',
      placeName: 'Chùa Thiên Mụ, Huế',
      tripTitle: 'Huế 3N2D 2026',
      lat: 16.458,
      lng: 107.552,
      color: Color(0xFF10A3FE),
    ),
    FriendMapPin(
      id: 'fp_3',
      name: 'Linsie',
      initials: 'LS',
      placeName: 'Đà Lạt',
      tripTitle: 'Cafe rừng thông',
      lat: 11.946,
      lng: 108.458,
      color: Color(0xFF0DBA66),
    ),
  ];
}

class RemoteExploreRepository implements ExploreRepository {
  RemoteExploreRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PlaceSummary>> getPlaces({String? city, String? query}) async {
    final hasQuery = query != null && query.trim().isNotEmpty;
    final hasCity = city != null && city.isNotEmpty && city != 'Tất cả';
    // P1-10: lưu response để hiển thị lại khi mất mạng.
    final cacheKey = 'explore_places:${city ?? ''}:${query ?? ''}';
    List<dynamic> rawPlaces;
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        hasQuery ? ApiConfig.placesSearch : ApiConfig.places,
        queryParameters: {
          if (hasQuery) 'q': query.trim(),
          if (!hasQuery && hasCity) 'city': city,
          'limit': 50,
        },
      );
      rawPlaces = res.data ?? const [];
      await OfflineCache.instance.put(cacheKey, rawPlaces);
    } on DioException catch (e) {
      if (!OfflineCache.isNetworkError(e)) rethrow;
      final cached = await OfflineCache.instance.get(cacheKey);
      if (cached == null) rethrow;
      rawPlaces = (cached as List?) ?? const [];
    }
    var savedIds = <String>{};
    try {
      final sRes = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.savedPlacesRecent,
        queryParameters: const {'limit': 100},
      );
      savedIds = (sRes.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => e['placeId'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {}
    final list = rawPlaces
        .map((e) => PlaceSummary.fromJson(e as Map<String, dynamic>))
        .map((p) => savedIds.contains(p.id) ? p.copyWith(isSaved: true) : p)
        .toList();
    if (hasQuery && hasCity) {
      return list.where((p) => p.city == city).toList();
    }
    return list;
  }

  @override
  Future<bool> toggleSavePlace(
    String placeId, {
    required bool currentlySaved,
  }) async {
    if (currentlySaved) {
      await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.savedPlacesRemove,
        data: {'placeId': placeId},
      );
      return false;
    }
    try {
      await _dioClient.dio.post<Map<String, dynamic>>(
        ApiConfig.savedPlaces,
        data: {'placeId': placeId},
      );
      return true;
    } catch (_) {
      // Nếu 409 đã lưu trước đó vẫn coi là đang lưu
      return true;
    }
  }

  @override
  Future<List<FoodItem>> getFoods({String? city}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.foods,
      queryParameters: {if (city != null && city.isNotEmpty) 'city': city},
    );
    return (res.data ?? const [])
        .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<CityWeather> getWeather(String city) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.weather,
      queryParameters: {'city': city},
    );
    return CityWeather.fromJson(res.data ?? const {});
  }

  @override
  Future<List<CityStoryGroup>> getCityStories() =>
      MockExploreRepository().getCityStories();

  @override
  Future<List<FriendMapPin>> getFriendPins() =>
      MockExploreRepository().getFriendPins();
}

final exploreRepositoryProvider = Provider<ExploreRepository>((ref) {
  if (EnvConfig.useMock) return MockExploreRepository();
  return RemoteExploreRepository(ref.watch(dioClientProvider));
});
