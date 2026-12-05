import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'stars_models.dart';

abstract interface class StarsRepository {
  /// Ví sao: số dư + lịch sử giao dịch.
  Future<StarWallet> getStars();

  /// Đổi sao. LƯU Ý: backend là PLACEHOLDER — chưa biết đổi sao lấy gì
  /// (StarExchangeTerms chưa rõ) nên server chỉ trừ sao + ghi giao dịch.
  Future<StarExchangeResult> exchangeStars(int amount);

  /// Ví AI credits: số dư.
  Future<AiCreditWallet> getAiCredits();

  /// Lịch sử giao dịch AI credits.
  Future<List<AiCreditTransaction>> getAiCreditTransactions();
}

class MockStarsRepository implements StarsRepository {
  var _stars = 0;
  var _credits = 500;

  final List<StarTransaction> _starTx = [
    StarTransaction(
      id: 'st_mock_1',
      amount: 5,
      reason: 'checkin',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    StarTransaction(
      id: 'st_mock_2',
      amount: -10,
      reason: 'trip_create',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
  ];

  final List<AiCreditTransaction> _creditTx = [
    AiCreditTransaction(
      id: 'ai_mock_1',
      amount: 500,
      reason: 'starter',
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    ),
  ];

  @override
  Future<StarWallet> getStars() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return StarWallet(
      balance: _stars,
      transactions: List.of(_starTx),
      total: _starTx.length,
    );
  }

  @override
  Future<StarExchangeResult> exchangeStars(int amount) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (amount <= 0 || amount > _stars) {
      throw Exception('Không đủ sao để đổi');
    }
    _stars -= amount;
    _starTx.insert(
      0,
      StarTransaction(
        id: 'st_mock_${DateTime.now().millisecondsSinceEpoch}',
        amount: -amount,
        reason: 'exchange',
        createdAt: DateTime.now(),
      ),
    );
    return StarExchangeResult(
      balance: _stars,
      exchanged: amount,
      note: 'Mock — quyền lợi đổi sao chưa được server công bố.',
    );
  }

  @override
  Future<AiCreditWallet> getAiCredits() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return AiCreditWallet(balance: _credits);
  }

  @override
  Future<List<AiCreditTransaction>> getAiCreditTransactions() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_creditTx);
  }
}

class RemoteStarsRepository implements StarsRepository {
  RemoteStarsRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<StarWallet> getStars() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.meStars,
      queryParameters: const {'limit': 50},
    );
    return StarWallet.fromJson(res.data ?? const {});
  }

  @override
  Future<StarExchangeResult> exchangeStars(int amount) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.meStarsExchange,
      data: {'amount': amount},
    );
    return StarExchangeResult.fromJson(res.data ?? const {});
  }

  @override
  Future<AiCreditWallet> getAiCredits() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.meAiCredits,
    );
    return AiCreditWallet.fromJson(res.data ?? const {});
  }

  @override
  Future<List<AiCreditTransaction>> getAiCreditTransactions() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.meAiCreditsTransactions,
      queryParameters: const {'limit': 50},
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AiCreditTransaction.fromJson)
        .toList();
  }
}

final starsRepositoryProvider = Provider<StarsRepository>((ref) {
  if (EnvConfig.useMock) return MockStarsRepository();
  return RemoteStarsRepository(ref.watch(dioClientProvider));
});
