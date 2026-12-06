import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../trip_detail/data/trip_models.dart';
import 'travel_book_models.dart';

abstract interface class TravelBookRepository {
  Future<TravelBook> getBook();

  /// Liệt kê các trang sách đã lưu của user (`GET /book/pages`) — đồng
  /// bộ đa thiết bị; trước đây client chỉ giữ danh sách trang local.
  Future<List<TravelBookPage>> listPages();

  Future<TravelBookPage> createPage(TravelBookPage page);
  Future<TravelBookPage> getPage(String pageId);

  /// Xuất sách của 1 trip ra file .docx (bytes) qua server
  /// (`POST /book/export-docx`). Trả null khi không xuất được ở chế
  /// độ demo (Mock: không có server để render — xem `exportDocxPayload`).
  Future<List<int>?> exportDocx(Trip trip);
}

/// Nội dung gửi lên `POST /book/export-docx` — server chỉ render đúng
/// nội dung này (không tự suy ra trip từ book).
Map<String, dynamic> exportDocxPayload(Trip trip) => {
  'title': trip.title,
  'dateRange': trip.dateRangeLabel,
  'destinations': trip.destinations,
  'notes': trip.notes.map((n) => n.text).toList(),
  'expenses': trip.expenses
      .map(
        (e) => {
          'title': e.title,
          'category': e.category,
          'amountVnd': e.amountVnd,
          'paidBy': e.paidBy,
          'dateLabel': e.dateLabel,
        },
      )
      .toList(),
  'memories': trip.memoryLabels,
};

/// Mock local: sách + trang giữ trong bộ nhớ (demo offline).
class MockTravelBookRepository implements TravelBookRepository {
  final TravelBook _book = const TravelBook(id: 'book_mock');
  final List<TravelBookPage> _pages = [];

  @override
  Future<TravelBook> getBook() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _book;
  }

  @override
  Future<List<TravelBookPage>> listPages() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return List.unmodifiable(_pages);
  }

  @override
  Future<TravelBookPage> createPage(TravelBookPage page) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final saved = TravelBookPage(
      id: 'page_${DateTime.now().millisecondsSinceEpoch}',
      bookId: _book.id,
      layout: page.layout,
      slots: page.slots,
    );
    _pages.add(saved);
    return saved;
  }

  @override
  Future<TravelBookPage> getPage(String pageId) async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return _pages.firstWhere(
      (p) => p.id == pageId,
      orElse: () => _pages.isNotEmpty
          ? _pages.first
          : const TravelBookPage(id: '', layout: 'default'),
    );
  }

  @override
  Future<List<int>?> exportDocx(Trip trip) async {
    // Chế độ demo (Mock): không có server để render .docx — Dart cũng
    // không có lib docx miễn phí tin cậy nên không render local được.
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return null;
  }

  /// Trang đã tạo trong phiên mock (để UI/preview dùng).
  List<TravelBookPage> get pages => List.unmodifiable(_pages);
}

class RemoteTravelBookRepository implements TravelBookRepository {
  RemoteTravelBookRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<TravelBook> getBook() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.travelBook,
    );
    return TravelBook.fromJson(res.data ?? const {});
  }

  @override
  Future<List<TravelBookPage>> listPages() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.travelBookPages,
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TravelBookPage.fromJson)
        .toList();
  }

  @override
  Future<TravelBookPage> createPage(TravelBookPage page) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.travelBookPages,
      data: page.toJson(),
    );
    return TravelBookPage.fromJson(res.data ?? const {});
  }

  @override
  Future<TravelBookPage> getPage(String pageId) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.travelBookPages}/$pageId',
    );
    return TravelBookPage.fromJson(res.data ?? const {});
  }

  @override
  Future<List<int>?> exportDocx(Trip trip) async {
    // File nhị phân: interceptor chỉ bóc envelope khi data là Map nên
    // bytes .docx đi qua nguyên vẹn.
    final res = await _dioClient.dio.post<List<int>>(
      ApiConfig.travelBookExportDocx,
      data: exportDocxPayload(trip),
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data;
  }
}

final travelBookRepositoryProvider = Provider<TravelBookRepository>((ref) {
  if (EnvConfig.useMock) return MockTravelBookRepository();
  return RemoteTravelBookRepository(ref.watch(dioClientProvider));
});

/// Trang sách dựng sẵn từ 1 trip — dùng chung cho Mock/Remote.
/// (Remote lưu từng trang lên server; Mock giữ trong bộ nhớ.)
Future<List<TravelBookPage>> buildAndSavePages(
  TravelBookRepository repo,
  Trip trip,
) async {
  final pages = buildPagesFromTrip(trip);
  final saved = <TravelBookPage>[];
  for (final page in pages) {
    saved.add(await repo.createPage(page));
  }
  return saved;
}
