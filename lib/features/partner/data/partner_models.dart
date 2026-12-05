/// Model đối tác.
/// Backend: `GET /v1/api/partner`, `POST /v1/api/partner-onboarding`
/// (`backend/app/routers/commerce_ai.py`, `schemas_commerce_ai.py`
/// `PartnerProfileOut`, `PartnerOnboardingCreate`).
/// Mọi shape đều là SUY LUẬN — parse chịu được field thiếu/null.
class PartnerProfile {
  const PartnerProfile({
    required this.id,
    required this.userId,
    this.organization = '',
    this.status = '',
    this.createdAt,
  });

  final String id;
  final String userId;

  /// Tên tổ chức / cửa hàng.
  final String organization;

  /// Trạng thái đăng ký: 'pending' | 'approved' | 'rejected'.
  final String status;
  final DateTime? createdAt;

  factory PartnerProfile.fromJson(Map<String, dynamic> json) =>
      PartnerProfile(
        id: (json['id'] as Object?)?.toString() ?? '',
        userId: (json['userId'] as Object?)?.toString() ?? '',
        organization: json['organization'] as String? ?? '',
        status: json['status'] as String? ?? '',
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  String get statusLabel => switch (status) {
    'pending' => 'Đang chờ duyệt',
    'approved' => 'Đã duyệt',
    'rejected' => 'Bị từ chối',
    _ => status.isEmpty ? 'Chưa đăng ký' : status,
  };
}

/// Bản nháp đăng ký đối tác (`GET/POST /partner-onboarding/drafts`).
class PartnerOnboardingDraft {
  const PartnerOnboardingDraft({
    required this.id,
    this.userId = '',
    this.data = const {},
    this.status = 'draft',
    this.createdAt,
  });

  final String id;
  final String userId;
  final Map<String, dynamic> data;
  final String status;
  final DateTime? createdAt;

  factory PartnerOnboardingDraft.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    return PartnerOnboardingDraft(
      id: (json['id'] as Object?)?.toString() ?? '',
      userId: (json['userId'] as Object?)?.toString() ?? '',
      data: rawData is Map<String, dynamic>
          ? rawData
          : (rawData is Map
                ? Map<String, dynamic>.from(rawData)
                : const {}),
      status: json['status'] as String? ?? 'draft',
      createdAt: json['createdAt'] is String
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }
}

/// Hoạt động do đối tác đăng (`GET/POST /partner/activities`,
/// khớp `ActivityOut` backend).
class PartnerActivity {
  const PartnerActivity({
    required this.id,
    this.title = '',
    this.description = '',
    this.city = '',
    this.placeId,
    this.priceMinor = 0,
    this.currency = 'VND',
    this.rating = 0,
    this.reviewCount = 0,
    this.images = const [],
    this.category = '',
    this.durationMinutes,
  });

  final String id;
  final String title;
  final String description;
  final String city;
  final String? placeId;
  final int priceMinor;
  final String currency;
  final double rating;
  final int reviewCount;
  final List<String> images;
  final String category;
  final int? durationMinutes;

  factory PartnerActivity.fromJson(Map<String, dynamic> json) {
    final rawImages = json['images'];
    return PartnerActivity(
      id: (json['id'] as Object?)?.toString() ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      city: json['city'] as String? ?? '',
      placeId: json['placeId'] as String?,
      priceMinor: (json['priceMinor'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'VND',
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      images: rawImages is List
          ? rawImages.map((e) => e.toString()).toList()
          : const [],
      category: json['category'] as String? ?? '',
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
    );
  }

  String get priceLabel {
    if (priceMinor <= 0) return 'Miễn phí';
    return '${priceMinor.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')} $currency';
  }
}

/// Khách sạn do đối tác quản lý (`GET /partner/hotels`,
/// khớp `HotelOut` backend).
class PartnerHotel {
  const PartnerHotel({
    required this.id,
    this.name = '',
    this.city = '',
    this.address = '',
    this.priceMinor = 0,
    this.rating = 0,
    this.reviewCount = 0,
    this.images = const [],
  });

  final String id;
  final String name;
  final String city;
  final String address;
  final int priceMinor;
  final double rating;
  final int reviewCount;
  final List<String> images;

  factory PartnerHotel.fromJson(Map<String, dynamic> json) {
    final rawImages = json['images'];
    return PartnerHotel(
      id: (json['id'] as Object?)?.toString() ?? '',
      name: json['name'] as String? ?? '',
      city: json['city'] as String? ?? '',
      address: json['address'] as String? ?? '',
      priceMinor: (json['priceMinor'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      images: rawImages is List
          ? rawImages.map((e) => e.toString()).toList()
          : const [],
    );
  }

  String get priceLabel {
    if (priceMinor <= 0) return 'Chưa có giá';
    return '${priceMinor.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')} VND/đêm';
  }
}

/// Mẫu tin nhắn nhanh của đối tác
/// (`GET /partner/conversations/templates` — backend trả 3 mẫu cứng).
class PartnerTemplate {
  const PartnerTemplate({
    required this.id,
    this.title = '',
    this.text = '',
  });

  final String id;
  final String title;
  final String text;

  factory PartnerTemplate.fromJson(Map<String, dynamic> json) =>
      PartnerTemplate(
        id: (json['id'] as Object?)?.toString() ?? '',
        title: json['title'] as String? ?? '',
        text: json['text'] as String? ?? '',
      );
}

/// Đánh giá về đối tác (`GET /partner/reviews`).
/// LƯU Ý: backend hiện luôn trả danh sách rỗng (model review thuộc cụm
/// khác, chưa có dữ liệu để đọc) nên model này chỉ để sẵn cho tương lai.
class PartnerReview {
  const PartnerReview({
    required this.id,
    this.authorName = '',
    this.rating = 0,
    this.text = '',
    this.createdAt,
  });

  final String id;
  final String authorName;
  final double rating;
  final String text;
  final DateTime? createdAt;

  factory PartnerReview.fromJson(Map<String, dynamic> json) =>
      PartnerReview(
        id: (json['id'] as Object?)?.toString() ?? '',
        authorName:
            json['authorName'] as String? ??
            json['userName'] as String? ??
            '',
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        text: json['text'] as String? ?? json['comment'] as String? ?? '',
        createdAt: json['createdAt'] is String
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}
