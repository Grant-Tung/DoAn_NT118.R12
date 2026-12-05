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

  factory MarketplaceItem.fromJson(Map<String, dynamic> json) =>
      MarketplaceItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        city: json['city'] as String? ?? '',
        type: json['type'] as String? ?? 'Hoạt động',
        priceVnd: (json['priceVnd'] as num?)?.toInt() ?? 0,
        rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
        partnerName: json['partnerName'] as String? ?? '',
        isKlook: json['isKlook'] as bool? ?? false,
        image: json['image'] as String? ?? '',
      );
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
