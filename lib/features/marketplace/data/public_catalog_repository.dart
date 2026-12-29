import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../events/data/events_models.dart';
import '../../explore/data/mock_catalog.dart';

/// Khách sạn công khai (`GET /v1/api/public/hotels`).
///
/// Backend đọc PHÒNG THỦ bảng `hotels` (module tiện ích): chưa có bảng thì trả []
/// kèm meta note. Shape hàng khách sạn chưa có schema chính thức nên
/// parse chịu thiếu field (mọi field đều optional trừ `id`).
class PublicHotel {
  const PublicHotel({
    required this.id,
    this.name = '',
    this.city = '',
    this.address = '',
    this.priceMinor,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String city;
  final String address;

  /// Giá 1 đêm (đơn vị nhỏ nhất của tiền tệ, vd: VND đồng).
  final int? priceMinor;
  final String? imageUrl;

  factory PublicHotel.fromJson(Map<String, dynamic> json) => PublicHotel(
    id: (json['id'] as Object?)?.toString() ?? '',
    name: (json['name'] as String?) ?? (json['title'] as String?) ?? '',
    city: (json['city'] as String?) ?? '',
    address: (json['address'] as String?) ?? '',
    priceMinor:
        (json['priceMinor'] as num?)?.toInt() ??
        (json['price_minor'] as num?)?.toInt(),
    imageUrl:
        (json['imageUrl'] as String?) ??
        (json['image'] as String?) ??
        (json['coverImage'] as String?),
  );
}

abstract interface class PublicCatalogRepository {
  /// Khách sạn công khai (`GET /public/hotels`).
  Future<List<PublicHotel>> getPublicHotels({int limit = 50});

  /// Sự kiện công khai (`GET /public/events`) — cùng shape `EventOut`
  /// với `/events` nên tái dùng [EventItem].
  Future<List<EventItem>> getPublicEvents({int limit = 50});
}

List<T> _parseList<T>(dynamic data, T Function(Map<String, dynamic>) fromJson) {
  final list = data is List ? data : const [];
  return list.whereType<Map<String, dynamic>>().map(fromJson).toList();
}

class MockPublicCatalogRepository implements PublicCatalogRepository {
  @override
  Future<List<PublicHotel>> getPublicHotels({int limit = 50}) async =>
      MockCatalog.hotels
          .take(limit)
          .map(
            (h) => PublicHotel(
              id: h.id,
              name: h.title,
              city: h.city,
              priceMinor: h.priceVnd,
              imageUrl: h.image,
            ),
          )
          .toList();

  @override
  Future<List<EventItem>> getPublicEvents({int limit = 50}) async =>
      MockCatalog.events.take(limit).toList();
}

class RemotePublicCatalogRepository implements PublicCatalogRepository {
  RemotePublicCatalogRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<PublicHotel>> getPublicHotels({int limit = 50}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.publicHotels,
      queryParameters: {'limit': limit},
    );
    return _parseList(res.data, PublicHotel.fromJson);
  }

  @override
  Future<List<EventItem>> getPublicEvents({int limit = 50}) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.publicEvents,
      queryParameters: {'limit': limit},
    );
    return _parseList(res.data, EventItem.fromJson);
  }
}

final publicCatalogRepositoryProvider = Provider<PublicCatalogRepository>((
  ref,
) {
  if (EnvConfig.useMock) return MockPublicCatalogRepository();
  return RemotePublicCatalogRepository(ref.watch(dioClientProvider));
});
