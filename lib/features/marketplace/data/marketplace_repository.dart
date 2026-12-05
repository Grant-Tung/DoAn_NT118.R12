import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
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
    ),
    MarketplaceItem(
      id: 'mk_3',
      title: 'Tour Săn mây Cầu Đất + Đồi chè',
      city: 'Đà Lạt',
      type: 'Hoạt động',
      priceVnd: 390000,
      rating: 4.9,
      partnerName: 'Dalat Local',
    ),
    MarketplaceItem(
      id: 'mk_4',
      title: 'Homestay Nhà Thông Xanh',
      city: 'Đà Lạt',
      type: 'Khách sạn',
      priceVnd: 920000,
      rating: 4.6,
      partnerName: 'Thong Xanh Host',
    ),
  ];

  @override
  Future<List<MarketplaceItem>> getCatalog() async => _catalog;

  @override
  Future<List<CartEntry>> getCart() async => const [];

  @override
  Future<List<CartEntry>> mutateCart(String itemId, int delta) async => const [];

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
    return (res.data ?? const [])
        .map((e) => MarketplaceItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<CartEntry>> getCart() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.marketplaceCart,
    );
    return (res.data ?? const [])
        .map((e) => CartEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<CartEntry>> mutateCart(String itemId, int delta) async {
    final res = await _dioClient.dio.post<List<dynamic>>(
      ApiConfig.marketplaceCartItems,
      data: {'itemId': itemId, 'delta': delta},
    );
    return (res.data ?? const [])
        .map((e) => CartEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<MarketplaceOrder>> getOrders() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.activityOrders,
    );
    return (res.data ?? const [])
        .map((e) => MarketplaceOrder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<MarketplaceOrder> checkout(List<CartEntry> currentCart) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.activityOrders,
    );
    return MarketplaceOrder.fromJson(res.data ?? const {});
  }
}

final marketplaceRepositoryProvider = Provider<MarketplaceRepository>((ref) {
  if (EnvConfig.useMock) return MockMarketplaceRepository();
  return RemoteMarketplaceRepository(ref.watch(dioClientProvider));
});
