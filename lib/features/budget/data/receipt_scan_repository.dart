import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';

/// Kết quả quét hóa đơn — khớp ReceiptScanOut (schemas_money.py).
/// Backend hiện là MOCK OCR: amount/description/category luôn null,
/// confidence 0.0, chỉ lưu ảnh. UI KHÔNG được tự điền số tiền giả.
class ReceiptScan {
  const ReceiptScan({
    required this.id,
    required this.imageUrl,
    this.amountMinor,
    this.description,
    this.category,
    this.confidence = 0.0,
    this.createdAt,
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
      note: json['note'] as String?,
    );
  }

  final String id;
  final String imageUrl;
  final int? amountMinor;
  final String? description;
  final String? category;
  final double confidence;
  final String? createdAt;
  final String? note;

  /// Backend là MOCK OCR nên không bao giờ đọc được số tiền thật.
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

class MockReceiptScanRepository implements ReceiptScanRepository {
  final List<ReceiptScan> _scans = [];

  @override
  Future<ReceiptScan> scanReceipt(XFile file) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    // Giả lập đúng hành vi MOCK OCR của server: chỉ lưu ảnh, không đọc số.
    final scan = ReceiptScan(
      id: 'scan_${DateTime.now().millisecondsSinceEpoch}',
      imageUrl: file.path,
      note: 'MOCK — chưa có OCR thật',
    );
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
        contentType: uploadContentType(file.name.isNotEmpty ? file.name : 'receipt.jpg'),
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

final receiptScanRepositoryProvider =
    Provider<ReceiptScanRepository>((ref) {
      if (EnvConfig.useMock) return MockReceiptScanRepository();
      return RemoteReceiptScanRepository(ref.watch(dioClientProvider));
    });
