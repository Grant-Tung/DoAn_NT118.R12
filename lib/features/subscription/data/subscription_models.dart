/// Gói PRO của tôi.
/// Backend: `GET /v1/api/me/subscription` (`backend/app/routers/money.py`,
/// `schemas_money.py` `SubscriptionOut`).
/// Server chỉ trả: isPro, proUntil, proDaysLeft — KHÔNG trả giá gói,
/// danh sách quyền lợi hay endpoint mua. Mọi shape đều là SUY LUẬN.
class SubscriptionSummary {
  const SubscriptionSummary({
    this.isPro = false,
    this.proUntil,
    this.proDaysLeft,
  });

  final bool isPro;
  final DateTime? proUntil;
  final int? proDaysLeft;

  factory SubscriptionSummary.fromJson(Map<String, dynamic> json) =>
      SubscriptionSummary(
        isPro: json['isPro'] as bool? ?? false,
        proUntil: json['proUntil'] is String
            ? DateTime.tryParse(json['proUntil'] as String)
            : null,
        proDaysLeft: (json['proDaysLeft'] as num?)?.toInt(),
      );

  String get statusLabel {
    if (!isPro) return 'Miễn phí';
    if (proDaysLeft != null) return 'PRO · còn $proDaysLeft ngày';
    return 'PRO';
  }
}
