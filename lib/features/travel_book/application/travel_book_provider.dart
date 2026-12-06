import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../trip_detail/data/trip_models.dart';
import '../data/travel_book_models.dart';
import '../data/travel_book_pdf.dart';
import '../data/travel_book_repository.dart';

class TravelBookState {
  const TravelBookState({
    this.book,
    this.pages = const [],
    this.isLoading = false,
    this.error,
    this.lastPdfPath,
    this.lastPdfSize = 0,
    this.lastDocxPath,
    this.lastDocxSize = 0,
  });

  final TravelBook? book;
  final List<TravelBookPage> pages;
  final bool isLoading;
  final String? error;

  /// Đường dẫn file PDF đã xuất gần nhất (thư mục tạm của app).
  final String? lastPdfPath;
  final int lastPdfSize;

  /// Đường dẫn file DOCX đã xuất gần nhất (thư mục tạm của app).
  final String? lastDocxPath;
  final int lastDocxSize;

  TravelBookState copyWith({
    TravelBook? book,
    List<TravelBookPage>? pages,
    bool? isLoading,
    String? error,
    String? lastPdfPath,
    int? lastPdfSize,
    String? lastDocxPath,
    int? lastDocxSize,
  }) => TravelBookState(
    book: book ?? this.book,
    pages: pages ?? this.pages,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    lastPdfPath: lastPdfPath ?? this.lastPdfPath,
    lastPdfSize: lastPdfSize ?? this.lastPdfSize,
    lastDocxPath: lastDocxPath ?? this.lastDocxPath,
    lastDocxSize: lastDocxSize ?? this.lastDocxSize,
  );
}

class TravelBookNotifier extends Notifier<TravelBookState> {
  @override
  TravelBookState build() {
    Future.microtask(load);
    return const TravelBookState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final repo = ref.read(travelBookRepositoryProvider);
      final book = await repo.getBook();
      if (!ref.mounted) return;
      // Danh sách trang đã lưu trên server (GET /book/pages) — đồng bộ
      // đa thiết bị; lỗi thì giữ danh sách rỗng, không làm hỏng màn hình.
      List<TravelBookPage> pages = const [];
      try {
        pages = await repo.listPages();
      } catch (_) {}
      if (!ref.mounted) return;
      state = state.copyWith(book: book, pages: pages, isLoading: false);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được sách ảnh: $e',
      );
    }
  }

  /// Dựng các trang sách từ 1 trip (bìa + thống kê + từng ngày + kỷ niệm)
  /// rồi lưu lên server (Remote) hoặc bộ nhớ (Mock).
  Future<void> createFromTrip(Trip trip) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final pages = await buildAndSavePages(
        ref.read(travelBookRepositoryProvider),
        trip,
      );
      state = state.copyWith(pages: pages, isLoading: false);
    } catch (e) {
      // Server lỗi: vẫn dựng trang local để xem trước + xuất PDF được.
      state = state.copyWith(
        pages: buildPagesFromTrip(trip),
        isLoading: false,
        error: 'Không lưu được trang lên server, đang dùng bản local: $e',
      );
    }
  }

  /// Xuất DOCX từ trip qua server (`POST /book/export-docx`), ghi vào
  /// thư mục tạm của app. Trả null khi server không render được (vd:
  /// chế độ demo Mock trả null — không có server, Dart không có lib
  /// docx miễn phí tin cậy nên không render local).
  Future<String?> exportDocx(Trip trip) async {
    try {
      final bytes = await ref
          .read(travelBookRepositoryProvider)
          .exportDocx(trip);
      if (bytes == null || bytes.isEmpty) return null;
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/travel_book_${trip.id}_${DateTime.now().millisecondsSinceEpoch}.docx',
      );
      await file.writeAsBytes(bytes);
      state = state.copyWith(
        lastDocxPath: file.path,
        lastDocxSize: bytes.length,
      );
      return file.path;
    } catch (e) {
      state = state.copyWith(error: 'Xuất DOCX thất bại: $e');
      return null;
    }
  }

  /// Xuất PDF từ trip + các trang đã dựng, ghi vào thư mục tạm của app.
  Future<String?> exportPdf(Trip trip) async {
    try {
      final pages = state.pages.isEmpty
          ? buildPagesFromTrip(trip)
          : state.pages;
      final bytes = await buildTravelBookPdf(trip, pages);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/travel_book_${trip.id}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await file.writeAsBytes(bytes);
      state = state.copyWith(
        lastPdfPath: file.path,
        lastPdfSize: bytes.length,
      );
      return file.path;
    } catch (e) {
      state = state.copyWith(error: 'Xuất PDF thất bại: $e');
      return null;
    }
  }
}

final travelBookProvider =
    NotifierProvider<TravelBookNotifier, TravelBookState>(
      TravelBookNotifier.new,
    );
