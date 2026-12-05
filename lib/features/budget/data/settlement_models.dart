/// Model quyết toán chia tiền (P1-8).
///
/// Shape theo backend-full (`backend/app/schemas_money.py`, router
/// `money.py`) — toàn bộ là SUY LUẬN, chưa đối chiếu traffic thật nên
/// mọi field đều chịu được thiếu/null.
class SettlementDebt {
  const SettlementDebt({
    required this.fromUserId,
    required this.toUserId,
    required this.amountVnd,
  });

  factory SettlementDebt.fromJson(Map<String, dynamic> json) =>
      SettlementDebt(
        fromUserId:
            (json['fromUserId'] as String?) ??
            (json['from_user_id'] as String?) ??
            '',
        toUserId:
            (json['toUserId'] as String?) ??
            (json['to_user_id'] as String?) ??
            '',
        amountVnd:
            (json['amount'] as num?)?.toInt() ??
            (json['amountMinor'] as num?)?.toInt() ??
            (json['amount_minor'] as num?)?.toInt() ??
            0,
      );

  final String fromUserId;
  final String toUserId;
  final int amountVnd;
}

class SettlementRecord {
  const SettlementRecord({
    required this.id,
    required this.tripId,
    required this.fromUserId,
    required this.toUserId,
    required this.amountVnd,
    required this.status,
    this.createdAt,
  });

  factory SettlementRecord.fromJson(Map<String, dynamic> json) {
    final amount =
        (json['amountMinor'] as num?)?.toInt() ??
        (json['amount_minor'] as num?)?.toInt() ??
        (json['amount'] as num?)?.toInt() ??
        0;
    return SettlementRecord(
      id: json['id'] as String? ?? '',
      tripId:
          (json['tripId'] as String?) ?? (json['trip_id'] as String?) ?? '',
      fromUserId:
          (json['fromUserId'] as String?) ??
          (json['from_user_id'] as String?) ??
          '',
      toUserId:
          (json['toUserId'] as String?) ?? (json['to_user_id'] as String?) ?? '',
      amountVnd: amount,
      status: (json['status'] as String?) ?? 'pending',
      createdAt:
          (json['createdAt'] as String?) ?? (json['created_at'] as String?),
    );
  }

  final String id;
  final String tripId;
  final String fromUserId;
  final String toUserId;
  final int amountVnd;
  final String status;
  final String? createdAt;

  bool get isPaid => status == 'paid';
}

class BudgetOverview {
  const BudgetOverview({
    required this.totalVnd,
    required this.perPersonVnd,
    required this.byCategory,
    required this.memberCount,
  });

  factory BudgetOverview.fromJson(Map<String, dynamic> json) {
    final rawByCategory =
        (json['byCategory'] as Map?) ?? (json['by_category'] as Map?) ?? const {};
    return BudgetOverview(
      totalVnd:
          (json['total'] as num?)?.toInt() ??
          (json['totalVnd'] as num?)?.toInt() ??
          0,
      perPersonVnd:
          (json['perPerson'] as num?)?.toInt() ??
          (json['per_person'] as num?)?.toInt() ??
          (json['perPersonVnd'] as num?)?.toInt() ??
          0,
      byCategory: rawByCategory.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      ),
      memberCount:
          (json['memberCount'] as num?)?.toInt() ??
          (json['member_count'] as num?)?.toInt() ??
          0,
    );
  }

  factory BudgetOverview.empty() => const BudgetOverview(
    totalVnd: 0,
    perPersonVnd: 0,
    byCategory: {},
    memberCount: 0,
  );

  final int totalVnd;
  final int perPersonVnd;
  final Map<String, int> byCategory;
  final int memberCount;
}

/// Thuật toán đơn giản hóa nợ (greedy min-cash-flow) — bản Dart của
/// `simplify_debts` trong `backend/app/routers/money.py`.
///
/// Đầu vào: số dư ròng mỗi người (đã trả − phải trả; dương = được nhận
/// lại, âm = còn nợ). Lặp lấy người nợ nhiều nhất trả cho người được
/// nhận nhiều nhất, tới khi hết nợ. Kết quả là danh sách khoản nợ tối
/// thiểu số giao dịch.
List<SettlementDebt> simplifyDebts(Map<String, int> balances) {
  final debtors = balances.entries
      .where((e) => e.value < 0)
      .map((e) => MapEntry(e.key, -e.value))
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final creditors = balances.entries
      .where((e) => e.value > 0)
      .map((e) => MapEntry(e.key, e.value))
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final result = <SettlementDebt>[];
  var i = 0;
  var j = 0;
  while (i < debtors.length && j < creditors.length) {
    var owe = debtors[i].value;
    var claim = creditors[j].value;
    final amount = owe < claim ? owe : claim;
    if (amount > 0) {
      result.add(
        SettlementDebt(
          fromUserId: debtors[i].key,
          toUserId: creditors[j].key,
          amountVnd: amount,
        ),
      );
    }
    owe -= amount;
    claim -= amount;
    if (owe == 0) {
      i++;
    } else {
      debtors[i] = MapEntry(debtors[i].key, owe);
    }
    if (claim == 0) {
      j++;
    } else {
      creditors[j] = MapEntry(creditors[j].key, claim);
    }
  }
  return result;
}
