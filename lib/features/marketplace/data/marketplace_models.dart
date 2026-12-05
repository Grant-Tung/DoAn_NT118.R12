import 'dart:convert';

/// Khớp nhóm model `ActivityBooking`, `ActivityDto`, `StarWallet`, `AiCreditWallet` (mục 6).
class MarketplaceItem {
  const MarketplaceItem({
    required this.id,
    required this.title,
    required this.city,
    required this.type, // Khách sạn, Hoạt động
    required this.priceVnd,
    required this.rating,
    required this.partnerName,
    this.isKlook = false,
    this.image = '',
  });

  final String id;
  final String title;
  final String city;
  final String type;
  final int priceVnd;
  final double rating;
  final String partnerName;
  final bool isKlook;

  /// Ảnh sản phẩm (asset local hoặc URL). Rỗng = UI dùng ảnh mặc định.
  final String image;

  /// Parse chịu cả shape mock (camelCase) lẫn shape thật của
  /// `GET /v1/api/public/marketplace-activities` (đã kiểm chứng bằng
  /// response thật 2026-12-05):
  /// `{"id": "water-puppet", "title": "Thang Long Water Puppet Show
  /// Ticket", "city": "Hà Nội", "price_minor": 119802, "rating": 4.5,
  /// "review_count": 3300, "images": "[]", "category": "",
  /// "partner_id": null, "place_id": null}`.
  /// Trước đây chỉ đọc `priceMinor` nên mọi hoạt động đều hiện 0đ,
  /// và không đọc `images` nên mọi item chung 1 ảnh fallback.
  factory MarketplaceItem.fromJson(Map<String, dynamic> json) {
    final price =
        (json['priceMinor'] as num?)?.toInt() ??
        (json['price_minor'] as num?)?.toInt() ??
        (json['priceVnd'] as num?)?.toInt() ??
        0;
    final category = (json['category'] as String?) ?? '';
    return MarketplaceItem(
      id: (json['id'] as Object?)?.toString() ?? '',
      title: (json['title'] as String?) ?? (json['name'] as String?) ?? '',
      city: (json['city'] as String?) ?? '',
      type: category.isNotEmpty
          ? category
          : (json['type'] as String?) ?? 'Hoạt động',
      priceVnd: price,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      partnerName:
          (json['partnerName'] as String?) ??
          (json['partnerId'] as String?) ??
          (json['partner_id'] as String?) ??
          'OnDetour Partner',
      isKlook: json['isKlook'] as bool? ?? false,
      image: _firstImage(json['image'], json['images']),
    );
  }

  /// Ảnh đầu tiên trong `image`/`images` (server trả `images` dạng
  /// chuỗi JSON `"[]"` hoặc list). Rỗng = UI/repository xoay ảnh thật.
  static String _firstImage(Object? image, Object? images) {
    if (image is String && image.isNotEmpty) return image;
    List<dynamic>? list;
    if (images is List) {
      list = images;
    } else if (images is String && images.isNotEmpty) {
      try {
        final decoded = jsonDecode(images);
        if (decoded is List) list = decoded;
      } catch (_) {
        // `images` không phải JSON list — coi như không có ảnh.
      }
    }
    if (list != null) {
      for (final e in list) {
        final s = e.toString();
        if (s.isNotEmpty) return s;
      }
    }
    return '';
  }
}

class CartEntry {
  const CartEntry({required this.item, required this.quantity});

  final MarketplaceItem item;
  final int quantity;

  factory CartEntry.fromJson(Map<String, dynamic> json) => CartEntry(
    item: MarketplaceItem.fromJson(
      json['item'] as Map<String, dynamic>? ?? const {},
    ),
    quantity: (json['quantity'] as num?)?.toInt() ?? 1,
  );

  CartEntry copyWith({int? quantity}) =>
      CartEntry(item: item, quantity: quantity ?? this.quantity);
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.title,
    required this.totalVnd,
    required this.status,
    required this.dateLabel,
  });

  final String id;
  final String title;
  final int totalVnd;
  final String status;
  final String dateLabel;

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json) =>
      MarketplaceOrder(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        totalVnd: (json['totalVnd'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? '',
        dateLabel: json['dateLabel'] as String? ?? '',
      );
}

/// Đặt khách sạn — khớp HotelBookingOut (schemas_commerce_ai.py).
class HotelBooking {
  const HotelBooking({
    required this.id,
    required this.hotelId,
    this.hotelName = '',
    this.checkIn = '',
    this.checkOut = '',
    this.rooms = 1,
    this.guests = 2,
    this.totalVnd = 0,
    this.status = 'pending',
  });

  factory HotelBooking.fromJson(Map<String, dynamic> json) => HotelBooking(
    id: (json['id'] as Object?)?.toString() ?? '',
    hotelId: (json['hotelId'] as Object?)?.toString() ?? '',
    hotelName: (json['hotelName'] as String?) ?? '',
    checkIn: (json['checkIn'] as String?) ?? '',
    checkOut: (json['checkOut'] as String?) ?? '',
    rooms: (json['rooms'] as num?)?.toInt() ?? 1,
    guests: (json['guests'] as num?)?.toInt() ?? 2,
    totalVnd:
        (json['totalMinor'] as num?)?.toInt() ??
        (json['totalVnd'] as num?)?.toInt() ??
        0,
    status: (json['status'] as String?) ?? 'pending',
  );

  final String id;
  final String hotelId;
  final String hotelName;
  final String checkIn;
  final String checkOut;
  final int rooms;
  final int guests;
  final int totalVnd;
  final String status;
}

/// Đặt hoạt động — khớp ActivityOrderOut (schemas_commerce_ai.py).
class ActivityBooking {
  const ActivityBooking({
    required this.id,
    required this.activityId,
    this.activityTitle = '',
    this.date = '',
    this.quantity = 1,
    this.totalVnd = 0,
    this.status = 'pending',
  });

  factory ActivityBooking.fromJson(Map<String, dynamic> json) =>
      ActivityBooking(
        id: (json['id'] as Object?)?.toString() ?? '',
        activityId: (json['activityId'] as Object?)?.toString() ?? '',
        activityTitle:
            (json['activityTitle'] as String?) ??
            (json['title'] as String?) ??
            '',
        date: (json['date'] as String?) ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        totalVnd:
            (json['totalMinor'] as num?)?.toInt() ??
            (json['totalVnd'] as num?)?.toInt() ??
            0,
        status: (json['status'] as String?) ?? 'pending',
      );

  final String id;
  final String activityId;
  final String activityTitle;
  final String date;
  final int quantity;
  final int totalVnd;
  final String status;
}

/// Hội thoại với đối tác — khớp ChatConversationOut (SUY LUẬN).
class PartnerConversation {
  const PartnerConversation({
    required this.id,
    this.title = '',
    this.partnerName = '',
    this.lastMessage = '',
    this.updatedAt,
  });

  factory PartnerConversation.fromJson(
    Map<String, dynamic> json,
  ) => PartnerConversation(
    id: (json['id'] as Object?)?.toString() ?? '',
    title: (json['title'] as String?) ?? (json['partnerName'] as String?) ?? '',
    partnerName: (json['partnerName'] as String?) ?? '',
    lastMessage: (json['lastMessage'] as String?) ?? '',
    updatedAt: json['updatedAt'] as String?,
  );

  final String id;
  final String title;
  final String partnerName;
  final String lastMessage;
  final String? updatedAt;
}

class PartnerMessage {
  const PartnerMessage({
    required this.id,
    required this.text,
    this.senderId = '',
    this.isMine = false,
    this.createdAt,
  });

  factory PartnerMessage.fromJson(Map<String, dynamic> json, String myUserId) =>
      PartnerMessage(
        id: (json['id'] as Object?)?.toString() ?? '',
        text: (json['text'] as String?) ?? '',
        senderId: (json['senderId'] as Object?)?.toString() ?? '',
        isMine:
            (json['senderId'] as Object?)?.toString() == myUserId ||
            (json['isMine'] as bool? ?? false),
        createdAt: json['createdAt'] as String?,
      );

  final String id;
  final String text;
  final String senderId;
  final bool isMine;
  final String? createdAt;
}
