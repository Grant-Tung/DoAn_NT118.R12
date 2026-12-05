import '../../../shared/widgets/app_images.dart';

/// Ảnh polaroid dùng chung cho một điểm dừng / hoạt động của trip.
///
/// Dùng ở CẢ 2 màn: trip của mình (chế độ Câu chuyện trong
/// `trip_detail_screen.dart`) và trip được chia sẻ
/// (`shared_trip_screen.dart`). Trước đây mỗi màn có 1 bản riêng:
/// màn chia sẻ đã map theo tên stop (vòng 1c1a911) nhưng màn trip của
/// mình vẫn xoay ảnh mù theo hash trong `_storyPhotoFor` — mà dữ liệu
/// server (real mode) đặt `category: 'Tham quan'` cho MỌI hoạt động
/// (`RemoteTripRepository._mapApiTrip`) nên sân bay và Meliá đều rơi
/// vào cùng pool địa điểm và nhận ảnh sai (tô bún / Cầu Vàng).
/// Chỉ giữ 1 bản ở đây để 2 màn không lệch nhau nữa.
///
/// Khớp từ khóa theo tên stop (không phân biệt hoa/thường, từ khóa cụ
/// thể trước). Tên không khớp thì khớp theo `category` (chỉ
/// `TripActivity` mới có — vd hoạt động mới thêm chỉ có category
/// 'Nhà hàng'); cuối cùng fallback xoay vòng danh sách ảnh Huế như cũ.
/// Không có ảnh máy bay trong kho ảnh nên stop sân bay dùng ảnh phương
/// tiện `hanoiTrainStreet` (đường tàu); tuyệt đối không dùng ảnh đồ ăn
/// cho stop này.
const stopPhotoFallback = [
  AppImages.hueTemple,
  AppImages.bunCha,
  AppImages.hueCitadel,
  AppImages.hueTemple,
  AppImages.hoiAnLanterns,
  AppImages.pho,
  AppImages.resortPool,
  AppImages.hueTemple,
  AppImages.seafood,
  AppImages.coffee,
];

/// Tên có chứa `word` dưới dạng 1 từ nguyên vẹn (tách theo ký tự không
/// phải chữ cái). Cần cho từ khóa ngắn như 'ốc' — `contains` thường sẽ
/// khớp nhầm bên trong từ khác, vd 'Quốc' trong 'Trường Quốc Học Huế'.
bool _hasWord(String lowerName, String word) =>
    lowerName.split(RegExp(r'[^\p{L}]+', unicode: true)).contains(word);

String photoForStop(String stopName, int index, {String category = ''}) {
  final name = stopName.toLowerCase();

  // 1. Sân bay — phương tiện.
  if (name.contains('sân bay') ||
      name.contains('cảng hàng không') ||
      name.contains('phú bài')) {
    return AppImages.hanoiTrainStreet;
  }

  // 2. Khách sạn / resort.
  if (name.contains('khách sạn') ||
      name.contains('melia') ||
      name.contains('meliá') ||
      name.contains('vinpearl') ||
      name.contains('resort')) {
    return AppImages.resortPool;
  }

  // 3. Di tích: chùa Thiên Mụ / pagoda -> ảnh chùa; còn lại -> thành.
  if (name.contains('thiên mụ') || name.contains('pagoda')) {
    return AppImages.hueTemple;
  }
  if (name.contains('chùa') ||
      name.contains('đền') ||
      name.contains('lăng') ||
      name.contains('cung') ||
      name.contains('thành') ||
      name.contains('citadel') ||
      name.contains('đại nội')) {
    return AppImages.hueCitadel;
  }

  // 4. Cầu Vàng / Bà Nà.
  if (name.contains('cầu vàng') || name.contains('bà nà')) {
    return AppImages.goldenBridge;
  }

  // 5. Phố cổ Hội An.
  if (name.contains('hội an') || name.contains('phố cổ')) {
    return AppImages.hoiAnLanterns;
  }

  // 6. Núi / săn mây Sa Pa — PHẢI trước luật đồ ăn 'chè' vì 'đồi chè'
  // là đồi chè (cảnh núi), không phải chè ăn.
  if (name.contains('săn mây') ||
      name.contains('ô quy hồ') ||
      name.contains('đồi chè')) {
    return AppImages.mountainClouds;
  }
  if (name.contains('thung lũng') || name.contains('mường hoa')) {
    return AppImages.saPaTerraces;
  }

  // 7. Biển / bãi tắm.
  if (name.contains('biển') ||
      name.contains('bãi') ||
      name.contains('beach')) {
    return AppImages.daNangBeach;
  }

  // 8. Chợ.
  if (name.contains('chợ')) {
    return AppImages.market;
  }

  // 9. Đồ ăn.
  if (name.contains('cà phê') || name.contains('coffee')) {
    return AppImages.coffee;
  }
  if (_hasWord(name, 'ốc') || name.contains('hải sản')) {
    return AppImages.seafood;
  }
  if (name.contains('phở')) {
    return AppImages.pho;
  }
  if (name.contains('bún')) {
    return AppImages.bunCha;
  }
  if (name.contains('quán') ||
      name.contains('cơm') ||
      name.contains('chè') ||
      name.contains('nhà hàng') ||
      name.contains('food')) {
    return AppImages.bunCha;
  }

  // 10. Tên không khớp từ khóa: khớp theo category (chỉ TripActivity
  // mới có — màn chia sẻ không truyền category).
  final cat = category.toLowerCase();
  if (cat.contains('khách sạn') || cat.contains('lưu trú')) {
    return AppImages.resortPool;
  }
  if (cat.contains('nhà hàng') || cat.contains('ăn uống')) {
    return AppImages.bunCha;
  }
  if (cat.contains('sân bay') || cat.contains('di chuyển')) {
    return AppImages.hanoiTrainStreet;
  }

  // 11. Không khớp gì: fallback xoay vòng như cũ.
  return stopPhotoFallback[index % stopPhotoFallback.length];
}
