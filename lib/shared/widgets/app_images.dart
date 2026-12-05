/// Tên asset ảnh demo theo ngữ nghĩa — mock data và UI dùng các hằng này
/// thay vì gõ path rời rạc, để không gắn nhầm ảnh (vd: ảnh Hội An chỉ
/// dùng cho Hội An). Ảnh cũ ở `assets/images/placeholders/` vẫn giữ lại
/// cho các chỗ chưa có ảnh mới phù hợp; xem `assets/images/ATTRIBUTION.md`
/// để biết nguồn + giấy phép từng ảnh.
class AppImages {
  const AppImages._();

  static const _places = 'assets/images/places';
  static const _food = 'assets/images/food';
  static const _people = 'assets/images/people';
  static const _feed = 'assets/images/feed';
  static const _ph = 'assets/images/placeholders';

  // --- Địa điểm ---
  static const halong = '$_places/halong.jpg';
  static const halongKayak = '$_places/halong_kayak.jpg';
  static const hoiAnLanterns = '$_places/hoian_lanterns.jpg';
  static const hoiAnTown = '$_places/hoian_town.jpg';
  static const goldenBridge = '$_places/golden_bridge.jpg';
  static const daNangBeach = '$_places/danang_beach.jpg';
  static const hueCitadel = '$_places/hue_citadel.jpg';
  static const hueTemple = '$_places/hue_temple.jpg';
  static const saPaTerraces = '$_places/sapa_terraces.jpg';
  static const haGiang = '$_places/hagiang.jpg';
  static const hanoiLake = '$_places/hanoi_lake.jpg';
  static const hanoiOld = '$_places/hanoi_old.jpg';
  static const hanoiTrainStreet = '$_places/hanoi_train.jpg';
  static const ninhBinh = '$_places/ninhbinh.jpg';
  static const mekong = '$_places/mekong.jpg';
  static const banGioc = '$_places/ban_gioc.jpg';
  static const saigon = '$_places/saigon.jpg';
  static const saigonStreet = '$_places/saigon_street.jpg';
  static const mountainClouds = '$_places/mountain_clouds.jpg';
  static const resortPool = '$_places/resort_pool.jpg';
  static const aoDai = '$_places/aodai.jpg';

  // --- Món ăn ---
  static const pho = '$_food/pho.jpg';
  static const noodle = '$_food/noodle.jpg';
  static const bunCha = '$_food/buncha.jpg';
  static const banhMi = '$_food/banhmi.jpg';
  static const hotpot = '$_food/hotpot.jpg';
  static const coffee = '$_food/coffee.jpg';
  static const seafood = '$_food/seafood.jpg';
  static const market = '$_food/market.jpg';

  // --- Chân dung (avatar) ---
  static const woman1 = '$_people/woman1.jpg';
  static const man1 = '$_people/man1.jpg';
  static const woman2 = '$_people/woman2.jpg';
  static const man2 = '$_people/man2.jpg';
  static const man3 = '$_people/man3.jpg';
  static const woman3 = '$_people/woman3.jpg';
  static const man4 = '$_people/man4.jpg';
  static const woman4 = '$_people/woman4.jpg';

  // --- Ảnh feed / chuyến đi ---
  static const friendsSea = '$_feed/friends_sea.jpg';
  static const hiker = '$_feed/hiker.jpg';
  static const travelPlan = '$_feed/travel_plan.jpg';
  static const camping = '$_feed/camping.jpg';

  // --- Ảnh cũ (placeholders) còn dùng làm fallback ---
  static const placeholderLake = '$_ph/lake.jpg';
  static const placeholderHueAerial = '$_ph/hue_aerial.jpg';
  static const placeholderForest = '$_ph/forest.jpg';
  static const placeholderLantern = '$_ph/lantern.jpg';
  static const placeholderStreetFood = '$_ph/street_food.jpg';
  static const placeholderBeef = '$_ph/beef.jpg';
  static const placeholderHotpot = '$_ph/hotpot.jpg';
  static const placeholderNoodle = '$_ph/noodle.jpg';
  static const placeholderPuppet = '$_ph/puppet.jpg';
  static const placeholderCathedral = '$_ph/cathedral.jpg';
  static const placeholderMausoleum = '$_ph/mausoleum.jpg';
}
