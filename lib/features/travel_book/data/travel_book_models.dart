import '../../trip_detail/data/trip_models.dart';

/// Model Travel book — khớp schema backend-full (schemas_commerce_ai.py:
/// TravelBookOut, TravelBookPageOut, TravelBookPageCreate).
/// Backend chỉ có GET /book (stats), GET /book/pages/{id}, POST /book/pages
/// (không có endpoint liệt kê trang) nên danh sách trang do client giữ.
/// Mọi shape backend đều là SUY LUẬN nên fromJson chịu được field thiếu/null.
class TravelBookStats {
  const TravelBookStats({
    this.days = 0,
    this.places = 0,
    this.cities = 0,
    this.totalSpentVnd = 0,
  });

  factory TravelBookStats.fromJson(Map<String, dynamic> json) =>
      TravelBookStats(
        days: (json['days'] as num?)?.toInt() ?? 0,
        places: (json['places'] as num?)?.toInt() ?? 0,
        cities: (json['cities'] as num?)?.toInt() ?? 0,
        totalSpentVnd:
            (json['totalSpent'] as num?)?.toInt() ??
            (json['totalSpentVnd'] as num?)?.toInt() ??
            0,
      );

  final int days;
  final int places;
  final int cities;
  final int totalSpentVnd;
}

class TravelBook {
  const TravelBook({required this.id, this.stats = const TravelBookStats()});

  factory TravelBook.fromJson(Map<String, dynamic> json) => TravelBook(
    id: (json['id'] as Object?)?.toString() ?? '',
    stats: json['stats'] is Map<String, dynamic>
        ? TravelBookStats.fromJson(json['stats'] as Map<String, dynamic>)
        : json['stats'] is Map
            ? TravelBookStats.fromJson(
                Map<String, dynamic>.from(json['stats'] as Map),
              )
            : const TravelBookStats(),
  );

  final String id;
  final TravelBookStats stats;
}

/// Một ô (slot) trong trang sách. `type`: cover | photo | text | stat | day.
/// Lưu dạng map để khớp trực tiếp `slots` JSON của backend (list[dict]).
class BookSlot {
  const BookSlot({
    required this.type,
    this.title = '',
    this.subtitle = '',
    this.image = '',
    this.value = '',
  });

  factory BookSlot.fromJson(Map<String, dynamic> json) => BookSlot(
    type: (json['type'] as String?) ?? 'text',
    title: (json['title'] as String?) ?? '',
    subtitle: (json['subtitle'] as String?) ?? '',
    image: (json['image'] as String?) ?? '',
    value: (json['value'] as Object?)?.toString() ?? '',
  );

  Map<String, dynamic> toJson() => {
    'type': type,
    'title': title,
    'subtitle': subtitle,
    'image': image,
    'value': value,
  };

  final String type;
  final String title;
  final String subtitle;

  /// Ảnh (asset local hoặc URL). Rỗng = slot chữ.
  final String image;
  final String value;
}

class TravelBookPage {
  const TravelBookPage({
    required this.id,
    this.bookId = '',
    this.layout = 'default',
    this.slots = const [],
  });

  factory TravelBookPage.fromJson(Map<String, dynamic> json) {
    final rawSlots = json['slots'];
    final slots = <BookSlot>[];
    if (rawSlots is List) {
      for (final s in rawSlots) {
        if (s is Map<String, dynamic>) {
          slots.add(BookSlot.fromJson(s));
        } else if (s is Map) {
          slots.add(BookSlot.fromJson(Map<String, dynamic>.from(s)));
        }
      }
    }
    return TravelBookPage(
      id: (json['id'] as Object?)?.toString() ?? '',
      bookId: (json['bookId'] as Object?)?.toString() ?? '',
      layout: (json['layout'] as String?) ?? 'default',
      slots: slots,
    );
  }

  Map<String, dynamic> toJson() => {
    'layout': layout,
    'slots': slots.map((s) => s.toJson()).toList(),
  };

  final String id;
  final String bookId;
  final String layout;
  final List<BookSlot> slots;
}

/// Dựng các trang sách từ 1 chuyến đi (thuần local, dùng chung cho cả
/// Mock lẫn Remote): trang bìa + thống kê + 1 trang mỗi ngày + trang kỷ niệm.
List<TravelBookPage> buildPagesFromTrip(Trip trip) {
  final pages = <TravelBookPage>[];
  final totalSpent = trip.expenses.fold<int>(0, (s, e) => s + e.amountVnd);
  final places = trip.activities.map((a) => a.title).toSet().length;

  pages.add(
    TravelBookPage(
      id: 'page_cover',
      layout: 'cover',
      slots: [
        BookSlot(
          type: 'cover',
          title: trip.title,
          subtitle: trip.dateRangeLabel,
          image: trip.coverImage,
          value: trip.destinations.join(' · '),
        ),
      ],
    ),
  );
  pages.add(
    TravelBookPage(
      id: 'page_stats',
      layout: 'stats',
      slots: [
        BookSlot(type: 'stat', title: 'Số ngày', value: '${trip.dayCount}'),
        BookSlot(
          type: 'stat',
          title: 'Điểm đến',
          value: '$places',
        ),
        BookSlot(
          type: 'stat',
          title: 'Thành viên',
          value: '${trip.members.length}',
        ),
        BookSlot(
          type: 'stat',
          title: 'Tổng chi',
          value: '$totalSpent',
        ),
      ],
    ),
  );
  for (var day = 1; day <= trip.dayCount; day++) {
    final acts = trip.activities.where((a) => a.dayIndex == day).toList();
    if (acts.isEmpty) continue;
    pages.add(
      TravelBookPage(
        id: 'page_day_$day',
        layout: 'day',
        slots: [
          BookSlot(type: 'day', title: 'Ngày $day', value: '${acts.length}'),
          for (final a in acts)
            BookSlot(
              type: 'text',
              title: a.title,
              subtitle: '${a.time} · ${a.category}',
              value: '${a.costVnd}',
            ),
        ],
      ),
    );
  }
  if (trip.memoryLabels.isNotEmpty) {
    pages.add(
      TravelBookPage(
        id: 'page_memories',
        layout: 'memories',
        slots: [
          for (var i = 0; i < trip.memoryLabels.length; i++)
            BookSlot(
              type: 'photo',
              title: trip.memoryLabels[i],
              image: trip.galleryImages.isNotEmpty
                  ? trip.galleryImages[i % trip.galleryImages.length]
                  : trip.coverImage,
            ),
        ],
      ),
    );
  }
  return pages;
}
