import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'settlement_models.dart';

abstract interface class SettlementRepository {
  /// Quyết toán đã tối giản của 1 trip (ai nợ ai bao nhiêu).
  Future<List<SettlementDebt>> getSettlements(String tripId);

  /// Tính lại + lưu quyết toán của trip (POST /settlements {tripId}).
  Future<List<SettlementRecord>> confirmSettlements(String tripId);

  /// Xác nhận đã trả 1 khoản (POST /settlements {settlementId, paid}).
  Future<SettlementRecord> confirmPaid(String settlementId);

  /// Nhắc nợ của tôi (các khoản pending tôi nợ / người khác nợ tôi).
  Future<List<SettlementRecord>> getWalletReminders();

  /// Tổng quan ngân sách trip: tổng, mỗi người, theo danh mục.
  Future<BudgetOverview> getBudget(String tripId);

  /// Tổng chi ví quy đổi sang 1 tiền tệ khác (`GET /wallet/converted`).
  /// Tỷ giá là bảng mock cố định phía server — UI ghi rõ "minh họa".
  Future<WalletConverted> getWalletConverted(String currency);

  /// Tên hiển thị của user (tra cứu 1 lần để map id → tên trong UI).
  Future<Map<String, String>> loadUserNames();
}

List<SettlementDebt> _parseDebts(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(SettlementDebt.fromJson)
      .toList();
}

List<SettlementRecord> _parseRecords(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(SettlementRecord.fromJson)
      .toList();
}

/// Dữ liệu mẫu dùng số liệu chuyến Huế: tổng 9.868.104đ, 12 người,
/// 822.342đ/người — 1 người trả hết, 11 người còn lại mỗi người nợ 822.342đ.
class MockSettlementRepository implements SettlementRepository {
  static const _payer = 'tung';
  static const _others = [
    'Kim',
    'Linh',
    'Minh',
    'Huy',
    'An',
    'Thu',
    'Nam',
    'Lan',
    'Duc',
    'Hoa',
    'Quang',
  ];

  @override
  Future<List<SettlementDebt>> getSettlements(String tripId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // Số dư ròng: payer +9.045.762 (đã trả 9.868.104 trừ phần của mình
    // 822.342), mỗi người còn lại −822.342. simplifyDebts (greedy) cho
    // đúng 11 khoản, mỗi khoản 822.342đ.
    final balances = <String, int>{_payer: 9868104 - 822342};
    for (final name in _others) {
      balances[name] = -822342;
    }
    return simplifyDebts(balances);
  }

  @override
  Future<List<SettlementRecord>> confirmSettlements(String tripId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final debts = await getSettlements(tripId);
    return [
      for (final d in debts)
        SettlementRecord(
          id: 's_${d.fromUserId}_${d.toUserId}',
          tripId: tripId,
          fromUserId: d.fromUserId,
          toUserId: d.toUserId,
          amountVnd: d.amountVnd,
          status: 'pending',
        ),
    ];
  }

  @override
  Future<SettlementRecord> confirmPaid(String settlementId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return SettlementRecord(
      id: settlementId,
      tripId: 'trip_hue',
      fromUserId: _others.first,
      toUserId: _payer,
      amountVnd: 822342,
      status: 'paid',
    );
  }

  @override
  Future<List<SettlementRecord>> getWalletReminders() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return [
      for (final name in _others.take(3))
        SettlementRecord(
          id: 'rem_$name',
          tripId: 'trip_hue',
          fromUserId: name,
          toUserId: _payer,
          amountVnd: 822342,
          status: 'pending',
        ),
    ];
  }

  @override
  Future<BudgetOverview> getBudget(String tripId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const BudgetOverview(
      totalVnd: 9868104,
      perPersonVnd: 822342,
      byCategory: {
        'Ăn uống': 2680000,
        'Di chuyển': 158000,
        'Hoạt động': 2900000,
        'Khác': 4130104,
      },
      memberCount: 12,
    );
  }

  @override
  Future<WalletConverted> getWalletConverted(String currency) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    // Tỷ giá mock — Y HỆT bảng mock phía backend (`MOCK_FX_RATES_VND_PER_UNIT`
    // trong money.py) để mock và remote cho cùng 1 kết quả minh họa.
    const rates = {
      'USD': 25000.0,
      'EUR': 27000.0,
      'GBP': 32000.0,
      'JPY': 170.0,
      'KRW': 19.0,
      'THB': 720.0,
      'SGD': 18600.0,
    };
    const totalVnd = 9868104;
    final rate = rates[currency] ?? 25000.0;
    return WalletConverted(
      currency: currency,
      totalVnd: totalVnd,
      convertedAmount: totalVnd / rate,
      rate: rate,
    );
  }

  @override
  Future<Map<String, String>> loadUserNames() async => {
    _payer: 'Công Tùng',
    for (final name in _others) name: name,
  };
}

class RemoteSettlementRepository implements SettlementRepository {
  RemoteSettlementRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<SettlementDebt>> getSettlements(String tripId) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.settlements,
      queryParameters: {'tripId': tripId},
    );
    return _parseDebts(res.data);
  }

  @override
  Future<List<SettlementRecord>> confirmSettlements(String tripId) async {
    final res = await _dioClient.dio.post<List<dynamic>>(
      ApiConfig.settlements,
      data: {'tripId': tripId},
    );
    return _parseRecords(res.data);
  }

  @override
  Future<SettlementRecord> confirmPaid(String settlementId) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.settlements,
      data: {'settlementId': settlementId, 'paid': true},
    );
    return SettlementRecord.fromJson(res.data ?? const {});
  }

  @override
  Future<List<SettlementRecord>> getWalletReminders() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.walletReminders,
      queryParameters: const {'limit': 50},
    );
    return _parseRecords(res.data);
  }

  @override
  Future<BudgetOverview> getBudget(String tripId) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.personalExpensesBudget,
      queryParameters: {'tripId': tripId},
    );
    return BudgetOverview.fromJson(res.data ?? const {});
  }

  @override
  Future<WalletConverted> getWalletConverted(String currency) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.walletConverted,
      queryParameters: {'currency': currency},
    );
    return WalletConverted.fromJson(res.data ?? const {});
  }

  @override
  Future<Map<String, String>> loadUserNames() async {
    try {
      final res = await _dioClient.dio.get<List<dynamic>>(
        ApiConfig.users,
        queryParameters: const {'limit': 100},
      );
      final map = <String, String>{};
      for (final raw in res.data ?? const []) {
        if (raw is Map<String, dynamic>) {
          final id = raw['id'] as String?;
          final name =
              (raw['displayName'] as String?) ??
              (raw['username'] as String?) ??
              '';
          if (id != null && id.isNotEmpty) map[id] = name;
        }
      }
      return map;
    } catch (_) {
      return const {};
    }
  }
}

final settlementRepositoryProvider = Provider<SettlementRepository>((ref) {
  if (EnvConfig.useMock) return MockSettlementRepository();
  return RemoteSettlementRepository(ref.watch(dioClientProvider));
});
