import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:travelplanner/core/offline/offline_cache.dart';
import 'package:travelplanner/core/offline/offline_queue.dart';
import 'package:travelplanner/features/budget/data/settlement_models.dart';

void main() {
  group('simplifyDebts (P1-8, greedy min-cash-flow)', () {
    test('Hue seed: 1 người trả hết 9.868.104đ, 11 người mỗi người nợ 822.342đ', () {
      // Số dư ròng = đã trả − phần của mình: người trả 9.868.104đ nhưng
      // phần của họ là 822.342đ nên chỉ được nhận lại 9.045.762đ.
      final balances = <String, int>{'tung': 9868104 - 822342};
      for (final name in [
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
      ]) {
        balances[name] = -822342;
      }
      final debts = simplifyDebts(balances);
      expect(debts.length, 11);
      for (final d in debts) {
        expect(d.toUserId, 'tung');
        expect(d.amountVnd, 822342);
      }
      final total = debts.fold<int>(0, (s, d) => s + d.amountVnd);
      expect(total, 9868104 - 822342);
    });

    test('3 người: nợ được gộp thành ít giao dịch nhất', () {
      final debts = simplifyDebts({'a': 100000, 'b': -60000, 'c': -40000});
      expect(debts.length, 2);
      expect(debts.map((d) => d.amountVnd).toList(), [60000, 40000]);
      expect(debts.every((d) => d.toUserId == 'a'), true);
    });

    test('đã cân bằng hoặc rỗng thì không có khoản nợ nào', () {
      expect(simplifyDebts({}), isEmpty);
      expect(simplifyDebts({'a': 0, 'b': 0}), isEmpty);
    });
  });

  group('OfflineQueueOp (P1-10)', () {
    test('toJson/fromJson giữ nguyên dữ liệu', () {
      final op = OfflineQueueOp(
        id: 'q_1',
        method: 'POST',
        path: '/v1/api/personal-expenses',
        body: const {'tripId': 'trip_hue', 'amount': 100000},
        label: 'Thêm chi tiêu',
        createdAt: DateTime(2026, 12, 5, 15, 0),
      );
      final restored = OfflineQueueOp.fromJson(op.toJson());
      expect(restored.id, 'q_1');
      expect(restored.method, 'POST');
      expect(restored.path, '/v1/api/personal-expenses');
      expect(restored.body['amount'], 100000);
      expect(restored.label, 'Thêm chi tiêu');
    });
  });

  group('OfflineCache (P1-10)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(const {});
    });

    test('put rồi get trả lại đúng JSON', () async {
      await OfflineCache.instance.put('test:key', [
        {'id': 'a'},
        {'id': 'b'},
      ]);
      final data = await OfflineCache.instance.get('test:key');
      expect(data, isA<List>());
      expect((data as List).length, 2);
    });

    test('quá TTL thì get trả null', () async {
      await OfflineCache.instance.put('test:old', {'id': 'x'});
      final data = await OfflineCache.instance.get(
        'test:old',
        ttl: Duration.zero,
      );
      expect(data, isNull);
    });

    test('isNetworkError chỉ true với lỗi mạng', () {
      expect(
        OfflineCache.isNetworkError(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.connectionError,
          ),
        ),
        true,
      );
      expect(
        OfflineCache.isNetworkError(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: RequestOptions(),
              statusCode: 500,
            ),
          ),
        ),
        false,
      );
    });
  });
}
