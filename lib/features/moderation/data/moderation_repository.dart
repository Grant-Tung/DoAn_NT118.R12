import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'report_models.dart';

/// Key lưu lịch sử báo cáo trên thiết bị (chỉ local — backend không có
/// endpoint tra cứu).
const String kMyReportsPrefsKey = 'my_reports_v1';

abstract interface class ModerationRepository {
  /// Gửi báo cáo lên server. Server chỉ trả {ok: true}.
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String detail = '',
  });

  /// Lịch sử báo cáo đã gửi (lưu local).
  Future<List<SubmittedReport>> listMyReports();

  /// Lưu 1 báo cáo vào lịch sử local.
  Future<void> saveMyReport(SubmittedReport report);
}

class RemoteModerationRepository implements ModerationRepository {
  RemoteModerationRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String detail = '',
  }) async {
    // Backend chỉ có 1 field `reason` nên gộp chi tiết vào sau dấu ':'.
    final fullReason = detail.trim().isEmpty
        ? reason
        : '$reason: ${detail.trim()}';
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.reports,
      data: {
        'targetType': targetType,
        'targetId': targetId,
        'reason': fullReason,
      },
    );
  }

  @override
  Future<List<SubmittedReport>> listMyReports() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kMyReportsPrefsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SubmittedReport.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveMyReport(SubmittedReport report) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await listMyReports();
    final updated = [report, ...current];
    await prefs.setString(
      kMyReportsPrefsKey,
      jsonEncode(updated.map((r) => r.toJson()).toList()),
    );
  }
}

class MockModerationRepository implements ModerationRepository {
  final List<SubmittedReport> _reports = [];

  @override
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String detail = '',
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  @override
  Future<List<SubmittedReport>> listMyReports() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return List.of(_reports);
  }

  @override
  Future<void> saveMyReport(SubmittedReport report) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _reports.insert(0, report);
  }
}

final moderationRepositoryProvider = Provider<ModerationRepository>((ref) {
  if (EnvConfig.useMock) return MockModerationRepository();
  return RemoteModerationRepository(ref.watch(dioClientProvider));
});
