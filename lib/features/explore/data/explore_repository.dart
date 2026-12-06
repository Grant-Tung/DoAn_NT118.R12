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
      image: AppImages.hanoiCathedral,
      gallery: const [
        AppImages.hanoiCathedral,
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
      image: AppImages.hanoiMausoleum,
      gallery: const [
        AppImages.hanoiMausoleum,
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
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.camping,
        AppImages.hanoiLake,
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
        AppImages.halong,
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
        AppImages.banGioc,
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
    // --- Chunk 7: thêm điểm Hà Nội (4 -> 10) ---
    PlaceSummary(
      id: 'p_hanoi_5',
      name: 'Văn Miếu – Quốc Tử Giám',
      city: 'Hà Nội',
      category: 'Tham quan',
      address: '58 Quốc Tử Giám, Đống Đa, Hà Nội, Vietnam',
      rating: 4.7,
      reviewCount: 10870,
      lat: 21.0308,
      lng: 105.8376,
      openHours: '08:00 - 17:00',
      description:
          'Trường đại học đầu tiên của Việt Nam, 82 bia tiến sĩ và Khuê Văn Các — biểu tượng của Hà Nội.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.hanoiOld,
      gallery: const [
        AppImages.hanoiOld,
        AppImages.hanoiLake,
        AppImages.hanoiCathedral,
      ],
      itineraryCount: 121,
    ),
    PlaceSummary(
      id: 'p_hanoi_6',
      name: 'Chùa Một Cột',
      city: 'Hà Nội',
      category: 'Tâm linh',
      address: 'Chùa Một Cột, Ba Đình, Hà Nội, Vietnam',
      rating: 4.6,
      reviewCount: 6940,
      lat: 21.0358,
      lng: 105.8336,
      openHours: '07:00 - 18:00',
      description:
          'Ngôi chùa hơn 1000 năm tuổi dựng trên một cột đá giữa hồ sen, ngay cạnh Lăng Bác.',
      accentColor: Color(0xFF6366F1),
      image: AppImages.hueTemple,
      gallery: const [
        AppImages.hueTemple,
        AppImages.hanoiLake,
        AppImages.hanoiOld,
      ],
      itineraryCount: 87,
    ),
    PlaceSummary(
      id: 'p_hanoi_7',
      name: 'Nhà hát Múa rối nước Thăng Long',
      city: 'Hà Nội',
      category: 'Giải trí',
      address: '57B Đinh Tiên Hoàng, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.7,
      reviewCount: 4820,
      lat: 21.0315,
      lng: 105.8513,
      openHours: '15:00 - 21:00',
      description:
          'Múa rối nước truyền thống ngay bên Hồ Gươm — nghệ thuật dân gian độc đáo của đồng bằng Bắc Bộ.',
      accentColor: Color(0xFFFF3B6B),
      image: AppImages.hanoiPuppet,
      gallery: const [
        AppImages.hanoiPuppet,
        AppImages.hanoiOld,
        AppImages.hanoiLake,
      ],
      itineraryCount: 64,
    ),
    PlaceSummary(
      id: 'p_hanoi_8',
      name: 'Chợ Đồng Xuân',
      city: 'Hà Nội',
      category: 'Mua sắm',
      address: 'Đồng Xuân, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.4,
      reviewCount: 7310,
      lat: 21.0383,
      lng: 105.8503,
      openHours: '06:00 - 19:00',
      description:
          'Chợ lớn nhất phố cổ, bán đủ vải vóc, quần áo, đồ lưu niệm và ẩm thực đường phố.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.hanoiOld,
      gallery: const [
        AppImages.hanoiOld,
        AppImages.hanoiTrainStreet,
        AppImages.hanoiLake,
      ],
      itineraryCount: 58,
    ),
    PlaceSummary(
      id: 'p_hanoi_9',
      name: 'Cầu Long Biên',
      city: 'Hà Nội',
      category: 'Tham quan',
      address: 'Cầu Long Biên, Hà Nội, Vietnam',
      rating: 4.6,
      reviewCount: 5980,
      lat: 21.0436,
      lng: 105.8579,
      openHours: 'Cả ngày',
      description:
          'Cây cầu thép hơn trăm năm tuổi bắc qua sông Hồng — điểm ngắm hoàng hôn và chụp ảnh nổi tiếng.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.hanoiTrainStreet,
      gallery: const [
        AppImages.hanoiTrainStreet,
        AppImages.hanoiLake,
        AppImages.hanoiOld,
      ],
      itineraryCount: 73,
    ),
    PlaceSummary(
      id: 'p_hanoi_10',
      name: 'Phố Tạ Hiện',
      city: 'Hà Nội',
      category: 'Đồ uống',
      address: 'Tạ Hiện, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.5,
      reviewCount: 8420,
      lat: 21.0339,
      lng: 105.8513,
      openHours: '17:00 - 02:00',
      description:
          'Phố bia vỉa hè nổi tiếng nhất Hà Nội, nhộn nhịp mỗi tối với khách Tây và giới trẻ.',
      accentColor: Color(0xFFE5484D),
      image: AppImages.hanoiOld,
      gallery: const [
        AppImages.hanoiOld,
        AppImages.hanoiLake,
        AppImages.hanoiTrainStreet,
      ],
      itineraryCount: 69,
    ),
    // --- Chunk 7: thêm điểm Huế (2 -> 9) ---
    PlaceSummary(
      id: 'p_hue_3',
      name: 'Lăng Khải Định',
      city: 'Huế',
      category: 'Tham quan',
      address: 'Khải Định, Hương Thủy, Huế, Vietnam',
      rating: 4.7,
      reviewCount: 4890,
      lat: 16.4330,
      lng: 107.5897,
      openHours: '07:00 - 17:30',
      description:
          'Lăng tẩm cầu kỳ nhất triều Nguyễn, khảm sành sứ và thủy tinh lộng lẫy trên sườn núi Châu Chữ.',
      accentColor: Color(0xFFE5484D),
      image: AppImages.hueCitadel,
      gallery: const [
        AppImages.hueCitadel,
        AppImages.hueTemple,
        AppImages.banGioc,
      ],
      itineraryCount: 67,
    ),
    PlaceSummary(
      id: 'p_hue_4',
      name: 'Lăng Minh Mạng',
      city: 'Huế',
      category: 'Tham quan',
      address: 'Hương Thọ, Hương Trà, Huế, Vietnam',
      rating: 4.7,
      reviewCount: 4210,
      lat: 16.4273,
      lng: 107.5723,
      openHours: '07:00 - 17:30',
      description:
          'Quần thể lăng tẩm hài hòa giữa hồ sen, cầu đá và rừng thông — được xem là lăng đẹp nhất xứ Huế.',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.hueCitadel,
      gallery: const [
        AppImages.hueCitadel,
        AppImages.hueTemple,
        AppImages.halong,
      ],
      itineraryCount: 61,
    ),
    PlaceSummary(
      id: 'p_hue_5',
      name: 'Lăng Tự Đức',
      city: 'Huế',
      category: 'Tham quan',
      address: 'Thủy Xuân, Huế, Vietnam',
      rating: 4.6,
      reviewCount: 3970,
      lat: 16.4325,
      lng: 107.5646,
      openHours: '07:00 - 17:30',
      description:
          'Khu lăng thơ mộng bên hồ Lưu Khiêm, nơi vua Tự Đức làm thơ và câu cá lúc sinh thời.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.hueTemple,
      gallery: const [
        AppImages.hueTemple,
        AppImages.hueCitadel,
        AppImages.banGioc,
      ],
      itineraryCount: 59,
    ),
    PlaceSummary(
      id: 'p_hue_6',
      name: 'Cầu Trường Tiền',
      city: 'Huế',
      category: 'Tham quan',
      address: 'Cầu Trường Tiền, Huế, Vietnam',
      rating: 4.6,
      reviewCount: 6120,
      lat: 16.4696,
      lng: 107.5856,
      openHours: 'Cả ngày',
      description:
          'Cây cầu thép 6 nhịp cong cong bắc qua sông Hương — biểu tượng của Huế, đẹp nhất lúc lên đèn.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.halong,
      gallery: const [
        AppImages.halong,
        AppImages.hueCitadel,
        AppImages.hueTemple,
      ],
      itineraryCount: 54,
    ),
    PlaceSummary(
      id: 'p_hue_7',
      name: 'Chợ Đông Ba',
      city: 'Huế',
      category: 'Mua sắm',
      address: 'Chợ Đông Ba, Huế, Vietnam',
      rating: 4.4,
      reviewCount: 3560,
      lat: 16.4733,
      lng: 107.5847,
      openHours: '05:00 - 19:00',
      description:
          'Chợ lớn nhất Huế bên bờ sông Hương: nón lá, áo dài, mè xửng và đủ món ăn vặt xứ Huế.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.hanoiOld,
      gallery: const [
        AppImages.hanoiOld,
        AppImages.hueTemple,
        AppImages.hueCitadel,
      ],
      itineraryCount: 47,
    ),
    PlaceSummary(
      id: 'p_hue_8',
      name: 'Sông Hương',
      city: 'Huế',
      category: 'Thiên nhiên',
      address: 'Sông Hương, Huế, Vietnam',
      rating: 4.7,
      reviewCount: 5280,
      lat: 16.4568,
      lng: 107.5907,
      openHours: 'Cả ngày',
      description:
          'Dòng sông thơ chảy qua lòng cố đô — đi thuyền rồng nghe ca Huế trên sông vào buổi tối.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.halong,
      gallery: const [
        AppImages.halong,
        AppImages.hueTemple,
        AppImages.hueCitadel,
      ],
      itineraryCount: 71,
    ),
    PlaceSummary(
      id: 'p_hue_9',
      name: 'Đồi Vọng Cảnh',
      city: 'Huế',
      category: 'Thiên nhiên',
      address: 'Đồi Vọng Cảnh, Huế, Vietnam',
      rating: 4.6,
      reviewCount: 2140,
      lat: 16.4363,
      lng: 107.5726,
      openHours: 'Cả ngày',
      description:
          'Ngọn đồi ngắm toàn cảnh sông Hương uốn lượn và lăng tẩm triều Nguyễn ẩn trong rừng thông.',
      accentColor: Color(0xFF22A06B),
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.hueTemple,
        AppImages.halong,
      ],
      itineraryCount: 38,
    ),
    // --- Chunk 7: thêm điểm Đà Lạt (2 -> 9) ---
    PlaceSummary(
      id: 'p_dalat_3',
      name: 'Hồ Xuân Hương',
      city: 'Đà Lạt',
      category: 'Thiên nhiên',
      address: 'Hồ Xuân Hương, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.6,
      reviewCount: 9870,
      lat: 11.9427,
      lng: 108.4576,
      openHours: 'Cả ngày',
      description:
          'Trái tim của Đà Lạt: hồ nước hình trăng lưỡi liềm giữa trung tâm, đạp vịt và dạo bộ buổi sớm.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.hanoiLake,
      gallery: const [
        AppImages.hanoiLake,
        AppImages.mountainClouds,
        AppImages.camping,
      ],
      itineraryCount: 133,
    ),
    PlaceSummary(
      id: 'p_dalat_4',
      name: 'Thung lũng Tình Yêu',
      city: 'Đà Lạt',
      category: 'Thiên nhiên',
      address: 'Thung lũng Tình Yêu, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.5,
      reviewCount: 6420,
      lat: 11.9599,
      lng: 108.4358,
      openHours: '07:00 - 17:00',
      description:
          'Thung lũng xanh với hồ Đa Thiện, đồi thông và vườn hoa — điểm hẹn lãng mạn nổi tiếng của Đà Lạt.',
      accentColor: Color(0xFFFF3B6B),
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.camping,
        AppImages.hanoiLake,
      ],
      itineraryCount: 88,
    ),
    PlaceSummary(
      id: 'p_dalat_5',
      name: 'Quảng trường Lâm Viên',
      city: 'Đà Lạt',
      category: 'Tham quan',
      address: 'Quảng trường Lâm Viên, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.5,
      reviewCount: 7340,
      lat: 11.9416,
      lng: 108.4580,
      openHours: 'Cả ngày',
      description:
          'Bông hoa dã quỳ và nụ atiso khổng lồ bằng kính bên Hồ Xuân Hương — điểm check-in không thể thiếu.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.hanoiLake,
        AppImages.camping,
      ],
      itineraryCount: 92,
    ),
    PlaceSummary(
      id: 'p_dalat_6',
      name: 'Nhà thờ Con Gà',
      city: 'Đà Lạt',
      category: 'Tâm linh',
      address: '15 Trần Phú, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.6,
      reviewCount: 5830,
      lat: 11.9429,
      lng: 108.4526,
      openHours: '05:00 - 18:00',
      description:
          'Nhà thờ chính tòa Đà Lạt với tháp chuông cao 47m và tượng gà trống trên đỉnh — kiến trúc Roman tiêu biểu.',
      accentColor: Color(0xFF6366F1),
      image: AppImages.hanoiCathedral,
      gallery: const [
        AppImages.hanoiCathedral,
        AppImages.mountainClouds,
        AppImages.hanoiLake,
      ],
      itineraryCount: 76,
    ),
    PlaceSummary(
      id: 'p_dalat_7',
      name: 'Dinh Bảo Đại III',
      city: 'Đà Lạt',
      category: 'Tham quan',
      address: '1 Triệu Việt Vương, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.5,
      reviewCount: 4190,
      lat: 11.9404,
      lng: 108.4552,
      openHours: '07:00 - 17:30',
      description:
          'Dinh thự mùa hè của vua Bảo Đại trên đồi thông, giữ nguyên nội thất và phòng làm việc hoàng gia.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.hanoiLake,
        AppImages.camping,
      ],
      itineraryCount: 63,
    ),
    PlaceSummary(
      id: 'p_dalat_8',
      name: 'Đồi chè Cầu Đất',
      city: 'Đà Lạt',
      category: 'Thiên nhiên',
      address: 'Đồi chè Cầu Đất, Xuân Trường, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.7,
      reviewCount: 4860,
      lat: 11.8850,
      lng: 108.6077,
      openHours: '07:00 - 17:00',
      description:
          'Đồi chè xanh mướt hơn trăm năm tuổi, săn mây buổi sớm và chụp ảnh giữa những luống chè thẳng tắp.',
      accentColor: Color(0xFF22A06B),
      image: AppImages.mountainClouds,
      gallery: const [
        AppImages.mountainClouds,
        AppImages.camping,
        AppImages.hanoiLake,
      ],
      itineraryCount: 57,
    ),
    PlaceSummary(
      id: 'p_dalat_9',
      name: 'Ga Đà Lạt',
      city: 'Đà Lạt',
      category: 'Tham quan',
      address: '1 Quang Trung, Đà Lạt, Lâm Đồng, Vietnam',
      rating: 4.6,
      reviewCount: 5120,
      lat: 11.9405,
      lng: 108.4565,
      openHours: '07:00 - 17:00',
      description:
          'Nhà ga cổ nhất Đông Dương với kiến trúc mái nhọn như núi Lang Biang, còn đầu máy hơi nước chạy tuyến ngắn.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.hanoiTrainStreet,
      gallery: const [
        AppImages.hanoiTrainStreet,
        AppImages.mountainClouds,
        AppImages.hanoiLake,
      ],
      itineraryCount: 69,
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
      image: AppImages.market,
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
    // --- Chunk 7: thêm món Hà Nội (5 -> 7) ---
    FoodItem(
      id: 'f_hn_6',
      name: 'Bún thang',
      city: 'Hà Nội',
      placeName: 'Bún thang Bà Đức, 48 Cầu Gỗ, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.6,
      reviewCount: 4280,
      ingredients: [
        'Bún rối',
        'Gà xé',
        'Giò lụa thái chỉ',
        'Trứng tráng mỏng',
        'Nước dùng gà trong',
      ],
      howToEat: 'Thêm mắm tôm và chanh, ăn nóng kèm rau răm.',
      regionalVariant: 'Món bún cầu kỳ bậc nhất Hà Nội, nước dùng trong veo.',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.bunCha,
    ),
    FoodItem(
      id: 'f_hn_7',
      name: 'Chả cá Lã Vọng',
      city: 'Hà Nội',
      placeName: 'Chả cá Lã Vọng, 14 Chả Cá, Hoàn Kiếm, Hà Nội, Vietnam',
      rating: 4.7,
      reviewCount: 5960,
      ingredients: [
        'Cá lăng',
        'Nghệ',
        'Thì là',
        'Hành lá',
        'Mắm tôm',
        'Bún rối',
      ],
      howToEat: 'Xào cá trên chảo nóng ngay tại bàn, ăn kèm bún và mắm tôm.',
      regionalVariant: 'Món ăn hơn 130 năm tuổi, chỉ có ở Hà Nội.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.seafood,
    ),
    // --- Chunk 7: thêm món Huế (1 -> 6) ---
    FoodItem(
      id: 'f_hue_2',
      name: 'Bún bò Huế',
      city: 'Huế',
      placeName: 'Bún bò Huế O Phượng, 24 Nguyễn Khuyến, Huế, Vietnam',
      rating: 4.8,
      reviewCount: 7340,
      ingredients: [
        'Bún bò to',
        'Bắp bò',
        'Giò heo',
        'Chả cua',
        'Sả',
        'Ớt sa tế',
      ],
      howToEat: 'Thêm rau sống, chanh và ớt sa tế cho cay nồng đúng vị Huế.',
      regionalVariant: 'Nước dùng sả ớt đậm đà, khác hẳn phở Bắc.',
      accentColor: Color(0xFFE5484D),
      image: AppImages.noodle,
    ),
    FoodItem(
      id: 'f_hue_3',
      name: 'Cơm hến',
      city: 'Huế',
      placeName: 'Cơm hến Hoa Đông, 64 kiệt 7 Ưng Bình, Vỹ Dạ, Huế, Vietnam',
      rating: 4.6,
      reviewCount: 4890,
      ingredients: ['Hến sông Hương', 'Cơm nguội', 'Rau thơm', 'Tóp mỡ', 'Mắm ruốc'],
      howToEat: 'Trộn đều với nước hến nóng, thêm ớt xanh và mắm ruốc.',
      regionalVariant: 'Món ăn dân dã đặc trưng xứ Huế, cay và đậm đà.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.noodle,
    ),
    FoodItem(
      id: 'f_hue_4',
      name: 'Chè Huế',
      city: 'Huế',
      placeName: 'Chè Hẻm, 29 Hùng Vương, Huế, Vietnam',
      rating: 4.7,
      reviewCount: 6210,
      ingredients: ['Chè hạt sen', 'Chè bột lọc bọc heo quay', 'Đậu xanh', 'Nước cốt dừa'],
      howToEat: 'Ăn chè nóng hoặc thêm đá, thử đủ 36 loại chè trong hẻm.',
      regionalVariant: 'Chè cung đình Huế với hàng chục vị lạ như chè heo quay.',
      accentColor: Color(0xFF8B5CF6),
      image: AppImages.market,
    ),
    FoodItem(
      id: 'f_hue_5',
      name: 'Bánh khoái',
      city: 'Huế',
      placeName: 'Bánh khoái Lạc Thiện, 6 Đinh Tiên Hoàng, Huế, Vietnam',
      rating: 4.5,
      reviewCount: 3120,
      ingredients: ['Bột gạo', 'Tôm', 'Thịt heo', 'Trứng', 'Nước lèo đậu phộng'],
      howToEat: 'Cuốn bánh với rau sống, chấm nước lèo đậu phộng béo bùi.',
      regionalVariant: 'Bánh chiên giòn rụm, nước chấm đậu phộng đặc trưng Huế.',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.market,
    ),
    FoodItem(
      id: 'f_hue_6',
      name: 'Nem lụi Huế',
      city: 'Huế',
      placeName: 'Nem lụi Tài Phú, 2 Điện Biên Phủ, Huế, Vietnam',
      rating: 4.6,
      reviewCount: 2740,
      ingredients: ['Thịt heo xay', 'Sả', 'Bánh tráng', 'Rau sống', 'Nước lèo'],
      howToEat: 'Nướng nem trên than hoa, cuốn bánh tráng chấm nước lèo.',
      regionalVariant: 'Nem nướng trên cây sả thơm lừng, ăn kèm rau sống.',
      accentColor: Color(0xFFFF3B6B),
      image: AppImages.market,
    ),
    // --- Chunk 7: thêm món Đà Lạt (1 -> 6) ---
    FoodItem(
      id: 'f_dl_2',
      name: 'Bánh tráng nướng',
      city: 'Đà Lạt',
      placeName: 'Bánh tráng nướng Dì Đinh, 26 Hoàng Diệu, Đà Lạt, Vietnam',
      rating: 4.7,
      reviewCount: 8930,
      ingredients: ['Bánh tráng', 'Trứng cút', 'Xúc xích', 'Phô mai', 'Hành lá'],
      howToEat: 'Ăn nóng ngay tại quầy, vừa thổi vừa cắn cho giòn.',
      regionalVariant: '"Pizza Đà Lạt" — món ăn vặt nổi tiếng nhất thành phố.',
      accentColor: Color(0xFFF59E0B),
      image: AppImages.market,
    ),
    FoodItem(
      id: 'f_dl_3',
      name: 'Lẩu gà lá é',
      city: 'Đà Lạt',
      placeName: 'Lẩu gà lá é Tao Ngộ, 5 Đường 3/4, Đà Lạt, Vietnam',
      rating: 4.7,
      reviewCount: 6540,
      ingredients: ['Gà ta', 'Lá é', 'Ớt hiểm', 'Nấm', 'Măng'],
      howToEat: 'Nhúng lá é vào nước lẩu sôi, ăn kèm bún và muối ớt xanh.',
      regionalVariant: 'Lá é chỉ mọc ở vùng cao, vị chua the đặc trưng.',
      accentColor: Color(0xFFFF3B6B),
      image: AppImages.hotpot,
    ),
    FoodItem(
      id: 'f_dl_4',
      name: 'Bánh căn',
      city: 'Đà Lạt',
      placeName: 'Bánh căn Nhà Chung, 13 Nhà Chung, Đà Lạt, Vietnam',
      rating: 4.6,
      reviewCount: 4380,
      ingredients: ['Bột gạo', 'Trứng cút', 'Tôm', 'Hành lá', 'Nước chấm xíu mại'],
      howToEat: 'Chấm ngập bánh vào chén nước xíu mại nóng, ăn kèm xoài xanh.',
      regionalVariant: 'Bánh đúc trong khuôn đất, vỏ giòn ruột mềm.',
      accentColor: Color(0xFF0DBA66),
      image: AppImages.market,
    ),
    FoodItem(
      id: 'f_dl_5',
      name: 'Kem bơ',
      city: 'Đà Lạt',
      placeName: 'Kem bơ Thanh Thảo, 76 Nguyễn Văn Trỗi, Đà Lạt, Vietnam',
      rating: 4.6,
      reviewCount: 7120,
      ingredients: ['Bơ sáp Đà Lạt', 'Kem dừa', 'Sữa đặc', 'Dừa khô'],
      howToEat: 'Khuấy đều kem với bơ dẻo rồi ăn lạnh ngay.',
      regionalVariant: 'Món tráng miệng "quốc dân" của Đà Lạt từ bơ sáp.',
      accentColor: Color(0xFF10A3FE),
      image: AppImages.market,
    ),
    FoodItem(
      id: 'f_dl_6',
      name: 'Ốc nhồi thịt',
      city: 'Đà Lạt',
      placeName: 'Ốc nhồi thịt 33, 33 Hai Bà Trưng, Đà Lạt, Vietnam',
      rating: 4.5,
      reviewCount: 3960,
      ingredients: ['Ốc bươu', 'Thịt heo xay', 'Sả', 'Gừng', 'Nước mắm gừng'],
      howToEat: 'Ăn nóng với nước mắm gừng, hợp tiết trời se lạnh Đà Lạt.',
      regionalVariant: 'Ốc nhồi thịt hấp sả — món nhậu nổi tiếng xứ lạnh.',
      accentColor: Color(0xFF0EA5E9),
      image: AppImages.seafood,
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
