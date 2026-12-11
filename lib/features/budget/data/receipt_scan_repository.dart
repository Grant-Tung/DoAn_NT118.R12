import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';

/// Kết quả quét hóa đơn — khớp ReceiptScanOut.
/// Bản demo chạy offline nên kết quả nhận diện là dữ liệu mẫu hợp lý
/// (xem [sampleReceiptScan]); UI luôn cho người dùng kiểm tra, sửa các
/// trường trước khi lưu thành khoản chi.
class ReceiptScan {
  const ReceiptScan({
    required this.id,
    required this.imageUrl,
    this.amountMinor,
    this.description,
    this.category,
    this.confidence = 0.0,
    this.createdAt,
    this.expenseDate,
    this.note,
  });

  factory ReceiptScan.fromJson(Map<String, dynamic> json) {
    return ReceiptScan(
      id: (json['id'] as Object?)?.toString() ?? '',
      imageUrl: (json['imageUrl'] as String?) ?? '',
      amountMinor: (json['amountMinor'] as num?)?.toInt(),
      description: json['description'] as String?,
      category: json['category'] as String?,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      createdAt: json['createdAt'] as String?,
      expenseDate: DateTime.tryParse(
        (json['expenseDate'] ?? json['date'] ?? '') as String,
      ),
      note: json['note'] as String?,
    );
  }

  final String id;
  final String imageUrl;

  /// Tổng tiền hóa đơn tính bằng VND.
  final int? amountMinor;

  /// Tên quán / mô tả khoản chi nhận diện được.
  final String? description;
  final String? category;
  final double confidence;
  final String? createdAt;

  /// Ngày chi in trên hóa đơn (nếu nhận diện được).
  final DateTime? expenseDate;
  final String? note;

  bool get hasOcrResult => amountMinor != null;

  String get dateLabel {
    final raw = createdAt;
    if (raw == null || raw.isEmpty) return '';
    return raw.split('T').first;
  }
}

abstract interface class ReceiptScanRepository {
  Future<ReceiptScan> scanReceipt(XFile file);
  Future<List<ReceiptScan>> getMyScans();
}

/// Hóa đơn mẫu cho bản demo offline: xoay vòng vài kết quả hợp lý theo
/// [seed] để mỗi lần quét cho một hóa đơn khác nhau. Đây là dữ liệu
/// mẫu tại máy — không gọi dịch vụ nhận diện nào.
ReceiptScan sampleReceiptScan({int seed = 0, String imageUrl = ''}) {
  const samples = <(String, int, String)>[
    ('Quán Bún Chả Hương Liên', 185000, 'Ăn uống'),
    ('Cà phê Cộng — Đinh Tiên Hoàng', 95000, 'Ăn uống'),
    ('Grab — sân bay về khách sạn', 145000, 'Di chuyển'),
    ('Chợ Bến Thành — quà lưu niệm', 320000, 'Mua sắm'),
    ('Vé tham quan Đại Nội', 200000, 'Hoạt động'),
  ];
  final sample = samples[seed.abs() % samples.length];
  final now = DateTime.now();
  return ReceiptScan(
    id: 'scan_${now.millisecondsSinceEpoch}',
    imageUrl: imageUrl,
    amountMinor: sample.$2,
    description: sample.$1,
    category: sample.$3,
    confidence: 0.92,
    createdAt: now.toIso8601String(),
    expenseDate: DateTime(now.year, now.month, now.day),
    note: 'Kết quả nhận diện mẫu — kiểm tra lại trước khi lưu',
  );
}

class MockReceiptScanRepository implements ReceiptScanRepository {
  final List<ReceiptScan> _scans = [];

  @override
  Future<ReceiptScan> scanReceipt(XFile file) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final scan = sampleReceiptScan(seed: _scans.length, imageUrl: file.path);
    _scans.insert(0, scan);
    return scan;
  }

  @override
  Future<List<ReceiptScan>> getMyScans() async => List.of(_scans);
}

class RemoteReceiptScanRepository implements ReceiptScanRepository {
  RemoteReceiptScanRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<ReceiptScan> scanReceipt(XFile file) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.name.isNotEmpty ? file.name : 'receipt.jpg',
        contentType: uploadContentType(
          file.name.isNotEmpty ? file.name : 'receipt.jpg',
        ),
      ),
    });
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.expensesReceiptScan,
      data: form,
    );
    return ReceiptScan.fromJson(res.data ?? const {});
  }

  @override
  Future<List<ReceiptScan>> getMyScans() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      '${ApiConfig.expensesReceiptScan}/me',
      queryParameters: const {'limit': 20},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ReceiptScan.fromJson)
        .toList();
  }
}

final receiptScanRepositoryProvider = Provider<ReceiptScanRepository>((ref) {
  if (EnvConfig.useMock) return MockReceiptScanRepository();
  return RemoteReceiptScanRepository(ref.watch(dioClientProvider));
});
