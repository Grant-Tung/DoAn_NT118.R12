import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_images.dart';
import '../../feed/data/feed_models.dart' show rotatingPhotoFor;
import 'marketplace_models.dart';

abstract interface class MarketplaceRepository {
  Future<List<MarketplaceItem>> getCatalog();
  Future<List<CartEntry>> getCart();
  Future<List<CartEntry>> mutateCart(String itemId, int delta);
  Future<List<MarketplaceOrder>> getOrders();
  Future<MarketplaceOrder> checkout(List<CartEntry> currentCart);

  // P1-4: đặt thật (khách sạn / hoạt động), chat đối tác.
  Future<List<HotelBooking>> getHotelBookings();
  Future<HotelBooking> bookHotel({
    required String hotelId,
    required String checkIn,
    required String checkOut,
    int rooms = 1,
    int guests = 2,
  });
  Future<List<ActivityBooking>> getActivityBookings();
  Future<ActivityBooking> bookActivity({
    required String activityId,
    required String date,
    int quantity = 1,
  });
  Future<List<PartnerConversation>> getPartnerConversations();
  Future<PartnerMessage> sendPartnerMessage(String conversationId, String text);
}

class MockMarketplaceRepository implements MarketplaceRepository {
  static const _catalog = [
    MarketplaceItem(
      id: 'mk_1',
      title: 'Meliá Vinpearl Hue — Phòng Deluxe',
      city: 'Huế',
      type: 'Khách sạn',
      priceVnd: 1850000,
      rating: 4.8,
      partnerName: 'Meliá Partner',
      image: AppImages.resortPool,
    ),
    MarketplaceItem(
      id: 'mk_2',
      title: 'Du thuyền Sông Hương & Ca Huế tối',
      city: 'Huế',
      type: 'Hoạt động',
      priceVnd: 250000,
      rating: 4.7,
      partnerName: 'Klook Experience',
      isKlook: true,
      image: AppImages.halongKayak,
    ),
    MarketplaceItem(
      id: 'mk_3',
      title: 'Tour Săn mây Cầu Đất + Đồi chè',
      city: 'Đà Lạt',
      type: 'Hoạt động',
      priceVnd: 390000,
      rating: 4.9,
      partnerName: 'Dalat Local',
      image: AppImages.mountainClouds,
    ),
    MarketplaceItem(
      id: 'mk_4',
      title: 'Homestay Nhà Thông Xanh',
      city: 'Đà Lạt',
      type: 'Khách sạn',
      priceVnd: 920000,
      rating: 4.6,
      partnerName: 'Thong Xanh Host',
      image: AppImages.camping,
    ),
    MarketplaceItem(
      id: 'mk_5',
      title: 'Tour thuyền kayak Vịnh Hạ Long 1 ngày',
      city: 'Quảng Ninh',
      type: 'Hoạt động',
      priceVnd: 650000,
      rating: 4.9,
      partnerName: 'Klook Experience',
      isKlook: true,
      image: AppImages.halong,
    ),
    MarketplaceItem(
      id: 'mk_6',
      title: 'Tour ẩm thực phố cổ Hội An buổi tối',
      city: 'Hội An',
      type: 'Hoạt động',
      priceVnd: 320000,
      rating: 4.8,
      partnerName: 'Hoi An Local',
      image: AppImages.hoiAnTown,
    ),
  ];

  @override
  Future<List<MarketplaceItem>> getCatalog() async => _catalog;

  @override
  Future<List<CartEntry>> getCart() async => const [];

  @override
  Future<List<CartEntry>> mutateCart(String itemId, int delta) async =>
      const [];

  @override
  Future<List<MarketplaceOrder>> getOrders() async => const [
    MarketplaceOrder(
      id: 'ORD-202601',
      title: 'Meliá Vinpearl Hue — Phòng Deluxe',
      totalVnd: 1850000,
      status: 'Đã xác nhận',
      dateLabel: '13/11/2026',
    ),
  ];

  @override
  Future<MarketplaceOrder> checkout(List<CartEntry> currentCart) async {
    final summary = currentCart
        .map((e) => '${e.item.title} (x${e.quantity})')
        .join(', ');
    final total = currentCart.fold<int>(
      0,
      (sum, e) => sum + e.item.priceVnd * e.quantity,
    );
    return MarketplaceOrder(
      id: 'ORD-${DateTime.now().millisecond.toString().padLeft(4, '0')}',
      title: summary,
      totalVnd: total,
      status: 'Đang xử lý',
      dateLabel: 'Hôm nay',
    );
  }

  // --- P1-4 mock: đặt thật lưu local ---

  final List<HotelBooking> _hotelBookings = [];
  final List<ActivityBooking> _activityBookings = [];
  final List<PartnerConversation> _conversations = [
    const PartnerConversation(
      id: 'conv_partner_1',
      title: 'Meliá Partner',
      partnerName: 'Meliá Partner',
      lastMessage: 'Chào bạn, phòng Deluxe còn trống cuối tuần này nhé!',
    ),
  ];
  final Map<String, List<PartnerMessage>> _messages = {};

  @override
  Future<List<HotelBooking>> getHotelBookings() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_hotelBookings);
  }

  @override
  Future<HotelBooking> bookHotel({
    required String hotelId,
    required String checkIn,
    required String checkOut,
    int rooms = 1,
    int guests = 2,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final item = _catalog.firstWhere(
      (i) => i.id == hotelId,
      orElse: () => _catalog.first,
    );
    final nights =
        DateTime.parse(checkOut).difference(DateTime.parse(checkIn)).inDays;
    final booking = HotelBooking(
      id: 'HB-${DateTime.now().millisecondsSinceEpoch}',
      hotelId: hotelId,
      hotelName: item.title,
      checkIn: checkIn,
      checkOut: checkOut,
      rooms: rooms,
      guests: guests,
      totalVnd: item.priceVnd * (nights > 0 ? nights : 1) * rooms,
      status: 'pending',
    );
    _hotelBookings.insert(0, booking);
    return booking;
  }

  @override
  Future<List<ActivityBooking>> getActivityBookings() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_activityBookings);
  }

  @override
  Future<ActivityBooking> bookActivity({
    required String activityId,
    required String date,
    int quantity = 1,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final item = _catalog.firstWhere(
      (i) => i.id == activityId,
      orElse: () => _catalog.first,
    );
    final booking = ActivityBooking(
      id: 'AB-${DateTime.now().millisecondsSinceEpoch}',
      activityId: activityId,
      activityTitle: item.title,
      date: date,
      quantity: quantity,
      totalVnd: item.priceVnd * quantity,
      status: 'pending',
    );
    _activityBookings.insert(0, booking);
    return booking;
  }

  @override
  Future<List<PartnerConversation>> getPartnerConversations() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_conversations);
  }

  @override
  Future<PartnerMessage> sendPartnerMessage(
    String conversationId,
    String text,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final msg = PartnerMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      text: text,
      isMine: true,
    );
    _messages.putIfAbsent(conversationId, () => []).add(msg);
    return msg;
  }
}

class RemoteMarketplaceRepository implements MarketplaceRepository {
  RemoteMarketplaceRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<MarketplaceItem>> getCatalog() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.publicMarketplaceActivities,
    );
    return (res.data ?? const []).map((raw) {
      final m = raw as Map<String, dynamic>;
      // §6.2-9: parse theo shape thật (price_minor snake_case — xem
      // MarketplaceItem.fromJson); server không trả ảnh nên xoay vòng
      // ảnh thật theo id thay vì mọi item chung 1 ảnh Nikon.
      final item = MarketplaceItem.fromJson(m);
      if (item.image.isNotEmpty) return item;
      return MarketplaceItem(
        id: item.id,
        title: item.title,
        city: item.city,
        type: item.type,
        priceVnd: item.priceVnd,
        rating: item.rating,
        partnerName: item.partnerName,
        isKlook: item.isKlook,
        image: rotatingPhotoFor(item.id),
      );
    }).toList();
  }

  @override
  Future<List<CartEntry>> getCart() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.marketplaceCart,
    );
    final rawItems = res.data?['items'] as List<dynamic>? ?? const [];
    return rawItems.map((raw) {
      final m = raw as Map<String, dynamic>;
      return CartEntry(
        item: MarketplaceItem(
          id: m['itemId'] as String? ?? '',
          title: m['title'] as String? ?? 'Hoạt động',
          city: '',
          type: m['itemType'] as String? ?? 'activity',
          priceVnd:
              (m['priceMinor'] as num?)?.toInt() ??
              (m['price_minor'] as num?)?.toInt() ??
              0,
          rating: 4.5,
          partnerName: 'OnDetour Partner',
        ),
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
      );
    }).toList();
  }

  @override
  Future<List<CartEntry>> mutateCart(String itemId, int delta) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.marketplaceCartItems,
      data: {
        'itemId': itemId,
        'itemType': 'activity',
        'quantity': delta > 0 ? delta : 1,
      },
    );
    return getCart();
  }

  @override
  Future<List<MarketplaceOrder>> getOrders() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.activityOrders,
    );
    return (res.data ?? const []).map((raw) {
      final m = raw as Map<String, dynamic>;
      return MarketplaceOrder(
        id: m['id'] as String? ?? '',
        title:
            (m['activityTitle'] as String?) ??
            (m['title'] as String?) ??
            'Đơn hàng',
        totalVnd:
            (m['totalMinor'] as num?)?.toInt() ??
            (m['totalVnd'] as num?)?.toInt() ??
            0,
        status: m['status'] as String? ?? 'confirmed',
        dateLabel: m['date'] as String? ?? 'Hôm nay',
      );
    }).toList();
  }

  @override
  Future<MarketplaceOrder> checkout(List<CartEntry> currentCart) async {
    final first = currentCart.first;
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.activityOrders,
      data: {
        'activityId': first.item.id,
        'date': DateTime.now().toIso8601String().split('T').first,
        'quantity': first.quantity,
      },
    );
    final m = res.data ?? const {};
    return MarketplaceOrder(
      id: m['id'] as String? ?? '',
      title: (m['activityTitle'] as String?) ?? first.item.title,
      totalVnd:
          (m['totalMinor'] as num?)?.toInt() ??
          (first.item.priceVnd * first.quantity),
      status: m['status'] as String? ?? 'confirmed',
      dateLabel: m['date'] as String? ?? 'Hôm nay',
    );
  }

  // --- P1-4: đặt thật + chat đối tác ---

  @override
  Future<List<HotelBooking>> getHotelBookings() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.hotelBookings,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HotelBooking.fromJson)
        .toList();
  }

  @override
  Future<HotelBooking> bookHotel({
    required String hotelId,
    required String checkIn,
    required String checkOut,
    int rooms = 1,
    int guests = 2,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.hotelBookings,
      data: {
        'hotelId': hotelId,
        'checkIn': checkIn,
        'checkOut': checkOut,
        'rooms': rooms,
        'guests': guests,
      },
    );
    return HotelBooking.fromJson(res.data ?? const {});
  }

  @override
  Future<List<ActivityBooking>> getActivityBookings() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.activityBookings,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ActivityBooking.fromJson)
        .toList();
  }

  @override
  Future<ActivityBooking> bookActivity({
    required String activityId,
    required String date,
    int quantity = 1,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.activityOrders,
      data: {'activityId': activityId, 'date': date, 'quantity': quantity},
    );
    return ActivityBooking.fromJson(res.data ?? const {});
  }

  @override
  Future<List<PartnerConversation>> getPartnerConversations() async {
    // LỆCH ĐÃ SỬA (hướng 2, 2026-12-06): ApiConfig.marketplaceChat đã
    // là '/v1/api/marketplace-chat/conversations' — code cũ nối thêm
    // '/conversations' thành '.../conversations/conversations' (404).
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.marketplaceChat,
      queryParameters: const {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PartnerConversation.fromJson)
        .toList();
  }

  @override
  Future<PartnerMessage> sendPartnerMessage(
    String conversationId,
    String text,
  ) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.marketplaceChat}/$conversationId/messages',
      data: {'text': text},
    );
    final m = res.data ?? const {};
    return PartnerMessage(
      id: (m['id'] as Object?)?.toString() ?? '',
      text: (m['text'] as String?) ?? text,
      senderId: (m['senderId'] as Object?)?.toString() ?? '',
      isMine: true,
    );
  }
}

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  if (EnvConfig.useMock) return MockMarketplaceRepository();
  return RemoteMarketplaceRepository(ref.watch(dioClientProvider));
});
