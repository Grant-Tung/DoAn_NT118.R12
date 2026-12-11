import '../../../shared/widgets/app_images.dart';

/// Kỷ niệm chuyến đi: ảnh + ghi chú checklist của một chuyến.
///
/// Cả hai loại cùng lưu trong một danh sách JSON ở
/// `LocalDemoStore.memoriesKey` (`tp_v1_memories`), phân biệt bằng field
/// `kind`: `'photo'` hoặc `'note'`. Mục mẫu có id `seed_...` nằm sẵn
/// trong code, mục người dùng tạo có id `usr_...`. Ảnh chỉ lưu đường dẫn
/// tương đối: `assets/...` cho ảnh mẫu trong app, `user_media/...` cho
/// ảnh chọn từ thư viện đã copy vào máy.

/// Bộ ảnh mẫu trong app để thêm vào kỷ niệm khi demo không muốn cấp
/// quyền thư viện ảnh (cùng cách làm với composer bài viết).
const kMemorySamplePhotos = [
  AppImages.hanoiLake,
  AppImages.hanoiOld,
  AppImages.halong,
  AppImages.hoiAnLanterns,
  AppImages.hueCitadel,
  AppImages.saPaTerraces,
  AppImages.daNangBeach,
  AppImages.goldenBridge,
  AppImages.ninhBinh,
  AppImages.camping,
  AppImages.mountainClouds,
  AppImages.friendsSea,
];

class MemoryPhoto {
  const MemoryPhoto({
    required this.id,
    this.tripId = '',
    required this.imagePath,
    this.caption = '',
    this.createdAt,
  });

  factory MemoryPhoto.fromJson(Map<String, dynamic> json) => MemoryPhoto(
    id: (json['id'] as Object?)?.toString() ?? '',
    tripId: (json['tripId'] as String?) ?? '',
    imagePath: (json['imagePath'] as String?) ?? '',
    caption: (json['caption'] as String?) ?? '',
    createdAt: json['createdAt'] as String?,
  );

  final String id;

  /// Chuyến đi gắn với ảnh. Rỗng = kỷ niệm chung (ảnh mẫu, hoặc thêm từ
  /// màn không gắn chuyến cụ thể) — hiện ở mọi chuyến.
  final String tripId;

  /// `assets/...` (ảnh mẫu) hoặc `user_media/...` (ảnh của mình).
  final String imagePath;
  final String caption;
  final String? createdAt;

  /// Ảnh do chính mình thêm — xóa được. Ảnh mẫu thì không.
  bool get isMine => id.startsWith('usr_');

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': 'photo',
    'tripId': tripId,
    'imagePath': imagePath,
    'caption': caption,
    'createdAt': createdAt,
  };
}

class MemoryNote {
  const MemoryNote({
    required this.id,
    this.tripId = '',
    required this.text,
    this.done = false,
    this.createdAt,
  });

  factory MemoryNote.fromJson(Map<String, dynamic> json) => MemoryNote(
    id: (json['id'] as Object?)?.toString() ?? '',
    tripId: (json['tripId'] as String?) ?? '',
    text: (json['text'] as String?) ?? '',
    done: json['done'] == true,
    createdAt: json['createdAt'] as String?,
  );

  final String id;
  final String tripId;
  final String text;
  final bool done;
  final String? createdAt;

  bool get isMine => id.startsWith('usr_');

  MemoryNote copyWith({bool? done}) => MemoryNote(
    id: id,
    tripId: tripId,
    text: text,
    done: done ?? this.done,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': 'note',
    'tripId': tripId,
    'text': text,
    'done': done,
    'createdAt': createdAt,
  };
}

/// Ảnh kỷ niệm mẫu hiện sẵn trong lưới (asset trong app).
const kSeedMemoryPhotos = [
  MemoryPhoto(
    id: 'seed_memory_photo_1',
    imagePath: AppImages.hanoiLake,
    caption: 'Bình minh Hồ Gươm',
    createdAt: '2026-11-20T06:30:00',
  ),
  MemoryPhoto(
    id: 'seed_memory_photo_2',
    imagePath: AppImages.hoiAnLanterns,
    caption: 'Đèn lồng Hội An',
    createdAt: '2026-11-18T19:45:00',
  ),
  MemoryPhoto(
    id: 'seed_memory_photo_3',
    imagePath: AppImages.saPaTerraces,
    caption: 'Ruộng bậc thang Sa Pa',
    createdAt: '2026-11-15T08:10:00',
  ),
  MemoryPhoto(
    id: 'seed_memory_photo_4',
    imagePath: AppImages.halong,
    caption: 'Vịnh Hạ Long',
    createdAt: '2026-11-12T16:20:00',
  ),
  MemoryPhoto(
    id: 'seed_memory_photo_5',
    imagePath: AppImages.hueCitadel,
    caption: 'Kinh thành Huế',
    createdAt: '2026-11-10T09:05:00',
  ),
  MemoryPhoto(
    id: 'seed_memory_photo_6',
    imagePath: AppImages.friendsSea,
    caption: 'Cả nhóm ở biển',
    createdAt: '2026-11-08T17:30:00',
  ),
];

/// Ghi chú mẫu để checklist không trống khi mới mở màn. Tick/xóa các mục
/// này vẫn lưu được: tick thì ghi bản sửa đè lên mẫu, xóa thì ẩn mẫu đi
/// (cơ chế `merged`/`removeById` của LocalDemoStore).
const kSeedMemoryNotes = [
  MemoryNote(
    id: 'seed_memory_note_1',
    text: 'In ảnh kỷ niệm tặng cả nhóm',
    createdAt: '2026-11-20T21:00:00',
  ),
  MemoryNote(
    id: 'seed_memory_note_2',
    text: 'Ghi lại quán ngon nhất chuyến đi',
    done: true,
    createdAt: '2026-11-19T21:00:00',
  ),
  MemoryNote(
    id: 'seed_memory_note_3',
    text: 'Sao lưu ảnh gốc lên Drive',
    createdAt: '2026-11-18T21:00:00',
  ),
];
