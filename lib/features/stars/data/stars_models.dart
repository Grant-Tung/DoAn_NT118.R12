/// Model ví sao + ví AI credits.
/// Backend: `GET /v1/api/me/stars` (số dư + lịch sử),
/// `POST /v1/api/me/stars/exchange`, `GET /v1/api/me/ai-credits`,
/// `GET /v1/api/me/ai-credits/transactions`
/// (`backend/app/routers/money.py`, `schemas_money.py`).
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class StarTransaction {
  const StarTransaction({
    required this.id,
    required this.amount,
    this.reason = '',
    this.refType,
    this.refId,
    this.createdAt,
  });

  final String id;

  /// Số sao thay đổi: dương = cộng, âm = trừ.
  final int amount;
  final String reason;
  final String? refType;
  final String? refId;
  final DateTime? createdAt;

  factory StarTransaction.fromJson(Map<String, dynamic> json) =>
      StarTransaction(
        id: json['id'] as String? ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        reason: json['reason'] as String? ?? '',
        refType: json['refType'] as String?,
        refId: json['refId'] as String?,
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );

  /// Nhãn hiển thị lý do giao dịch (reason là chuỗi tự do từ server).
  String get reasonLabel => switch (reason) {
    'checkin' => 'Check-in',
    'quest' => 'Hoàn thành quest',
    'review' => 'Đánh giá',
    'trip_create' => 'Mở chuyến đi mới',
    'exchange' => 'Đổi sao',
    'starter' => 'Quà chào mừng',
    'referral' => 'Giới thiệu bạn bè',
    '' => 'Giao dịch sao',
    _ => reason,
  };
}

class StarWallet {
  const StarWallet({
    required this.balance,
    this.transactions = const [],
    this.total = 0,
  });

  final int balance;
  final List<StarTransaction> transactions;
  final int total;

  factory StarWallet.fromJson(Map<String, dynamic> json) {
    final rawTx = json['transactions'];
    final txList = rawTx is List ? rawTx : const [];
    return StarWallet(
      balance: (json['balance'] as num?)?.toInt() ?? 0,
      transactions: txList
          .whereType<Map<String, dynamic>>()
          .map(StarTransaction.fromJson)
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? txList.length,
    );
  }
}

class AiCreditTransaction {
  const AiCreditTransaction({
    required this.id,
    required this.amount,
    this.reason = '',
    this.refType,
    this.refId,
    this.createdAt,
  });

  final String id;

  /// Số credit thay đổi: dương = cộng, âm = trừ.
  final int amount;
  final String reason;
  final String? refType;
  final String? refId;
  final DateTime? createdAt;

  factory AiCreditTransaction.fromJson(Map<String, dynamic> json) =>
      AiCreditTransaction(
        id: json['id'] as String? ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        reason: json['reason'] as String? ?? '',
        refType: json['refType'] as String?,
        refId: json['refId'] as String?,
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );

  String get reasonLabel => switch (reason) {
    'ai_trip' => 'Tạo lịch trình bằng AI',
    'purchase' => 'Nạp credits',
    'starter' => 'Quà chào mừng',
    '' => 'Giao dịch AI credits',
    _ => reason,
  };
}

class AiCreditWallet {
  const AiCreditWallet({required this.balance});

  final int balance;

  factory AiCreditWallet.fromJson(Map<String, dynamic> json) =>
      AiCreditWallet(balance: (json['balance'] as num?)?.toInt() ?? 0);
}

class StarExchangeResult {
  const StarExchangeResult({
    required this.balance,
    required this.exchanged,
    this.note,
  });

  final int balance;
  final int exchanged;
  final String? note;

  factory StarExchangeResult.fromJson(Map<String, dynamic> json) =>
      StarExchangeResult(
        balance: (json['balance'] as num?)?.toInt() ?? 0,
        exchanged: (json['exchanged'] as num?)?.toInt() ?? 0,
        note: json['note'] as String?,
      );
}
