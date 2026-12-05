/// Báo cáo vi phạm.
/// Backend: `POST /v1/api/reports` (`backend/app/routers/system.py`,
/// `schemas_system.py` `ReportCreate`: target_type, target_id, reason).
/// Backend chỉ nhận báo cáo, KHÔNG có endpoint liệt kê/tra cứu trạng
/// thái xử lý — lịch sử "Báo cáo của tôi" chỉ lưu trên thiết bị.
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class ReportReason {
  const ReportReason(this.key, this.label);

  final String key;
  final String label;

  static const List<ReportReason> all = [
    ReportReason('spam', 'Spam / quảng cáo'),
    ReportReason('inappropriate', 'Nội dung không phù hợp'),
    ReportReason('scam', 'Lừa đảo'),
    ReportReason('harassment', 'Quấy rối / xúc phạm'),
    ReportReason('other', 'Lý do khác'),
  ];

  static ReportReason byKey(String key) =>
      all.firstWhere((r) => r.key == key, orElse: () => all.last);
}

/// Một báo cáo đã gửi — chỉ lưu local (SharedPreferences).
class SubmittedReport {
  const SubmittedReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    this.targetLabel = '',
    required this.reason,
    this.detail = '',
    required this.createdAt,
  });

  final String id;

  /// 'post' | 'place' | 'comment' | 'user' | 'review'.
  final String targetType;
  final String targetId;

  /// Nhãn hiển thị (vd: tiêu đề bài đăng, tên địa điểm).
  final String targetLabel;
  final String reason;
  final String detail;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetType': targetType,
    'targetId': targetId,
    'targetLabel': targetLabel,
    'reason': reason,
    'detail': detail,
    'createdAt': createdAt.toIso8601String(),
  };

  factory SubmittedReport.fromJson(Map<String, dynamic> json) =>
      SubmittedReport(
        id: (json['id'] as Object?)?.toString() ?? '',
        targetType: json['targetType'] as String? ?? '',
        targetId: (json['targetId'] as Object?)?.toString() ?? '',
        targetLabel: json['targetLabel'] as String? ?? '',
        reason: json['reason'] as String? ?? '',
        detail: json['detail'] as String? ?? '',
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String) ??
                  DateTime.now()
            : DateTime.now(),
      );

  String get reasonLabel => ReportReason.byKey(reason).label;
}
