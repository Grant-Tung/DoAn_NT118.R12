import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_images.dart';
import 'marketplace_models.dart';

abstract interface class MarketplaceRepository {
  Future<List<MarketplaceItem>> getCatalog();
  Future<List<CartEntry>> getCart();
  Future<List<CartEntry>> mutateCart(String itemId, int delta);
  Future<List<MarketplaceOrder>> getOrders();
  Future<MarketplaceOrder> checkout(List<CartEntry> currentCart);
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
      return MarketplaceItem(
        id: m['id'] as String? ?? '',
        title: m['title'] as String? ?? '',
        city: m['city'] as String? ?? '',
        type: (m['category'] as String?)?.isNotEmpty == true
            ? m['category'] as String
            : 'Hoạt động',
        priceVnd:
            (m['priceMinor'] as num?)?.toInt() ??
            (m['priceVnd'] as num?)?.toInt() ??
            0,
        rating: (m['rating'] as num?)?.toDouble() ?? 4.5,
        partnerName:
            (m['partnerName'] as String?) ??
            (m['partnerId'] as String?) ??
            'OnDetour Partner',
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
          priceVnd: (m['priceMinor'] as num?)?.toInt() ?? 0,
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
}

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  if (EnvConfig.useMock) return MockMarketplaceRepository();
  return RemoteMarketplaceRepository(ref.watch(dioClientProvider));
});
