import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../marketplace/data/marketplace_models.dart';
import 'partner_models.dart';

abstract interface class PartnerRepository {
  /// Hồ sơ đối tác của tôi. null = chưa đăng ký (server trả 404).
  Future<PartnerProfile?> getProfile();

  /// Trạng thái đăng ký của tôi (profile nếu có, không thì draft mới
  /// nhất). null = chưa đăng ký bao giờ (server trả 404).
  Future<PartnerProfile?> getOnboardingStatus();

  /// Gửi đăng ký đối tác (tạo profile status 'pending').
  /// Đã đăng ký rồi → server trả 409.
  Future<PartnerProfile> submitOnboarding({
    required String organization,
    Map<String, dynamic> data = const {},
  });

  /// Lưu bản nháp đăng ký.
  Future<PartnerOnboardingDraft> saveDraft(Map<String, dynamic> data);

  /// Danh sách bản nháp của tôi.
  Future<List<PartnerOnboardingDraft>> listDrafts();

  /// Hoạt động do tôi (đối tác) đăng.
  Future<List<PartnerActivity>> listActivities();

  /// Tạo hoạt động mới (chỉ partner đã approved — server trả 403 nếu
  /// chưa được duyệt).
  Future<PartnerActivity> createActivity({
    required String title,
    String description = '',
    String city = '',
    String? placeId,
    int priceMinor = 0,
    String currency = 'VND',
    String category = '',
    int? durationMinutes,
  });

  /// Khách sạn do tôi quản lý.
  Future<List<PartnerHotel>> listHotels();

  /// Tổ chức của tôi (server trả [] khi chưa có).
  Future<List<PartnerProfile>> listOrganizations();

  /// Địa điểm của tôi (server hiện luôn trả []).
  Future<List<Map<String, dynamic>>> listPlaces();

  /// Đánh giá về tôi (server hiện luôn trả []).
  Future<List<PartnerReview>> listReviews();

  /// Hội thoại với khách.
  Future<List<PartnerConversation>> listConversations();

  /// Mẫu tin nhắn nhanh (server trả 3 mẫu cứng).
  Future<List<PartnerTemplate>> listTemplates();

  /// Xác nhận khách đã dùng đơn (redeem).
  Future<void> redeemOrder(String orderId);
}

List<T> _parseList<T>(
  dynamic data,
  T Function(Map<String, dynamic>) fromJson,
) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(fromJson)
      .toList();
}

class MockPartnerRepository implements PartnerRepository {
  PartnerProfile? _profile;

  final List<PartnerActivity> _activities = [
    const PartnerActivity(
      id: 'pa_mock_1',
      title: 'Tour thuyền Hồ Hoàn Kiếm buổi sáng',
      description: 'Ngắm bình minh trên hồ, nghe kể chuyện Tháp Rùa.',
      city: 'Hà Nội',
      priceMinor: 250000,
      rating: 4.8,
      reviewCount: 12,
      category: 'Tour',
      durationMinutes: 120,
    ),
  ];

  final List<PartnerHotel> _hotels = [
    const PartnerHotel(
      id: 'ph_mock_1',
      name: 'Khách sạn Phố Cổ (mẫu)',
      city: 'Hà Nội',
      address: '36 Hàng Đào, Hoàn Kiếm',
      priceMinor: 850000,
      rating: 4.6,
      reviewCount: 8,
    ),
  ];

  @override
  Future<PartnerProfile?> getProfile() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _profile;
  }

  @override
  Future<PartnerProfile?> getOnboardingStatus() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _profile;
  }

  @override
  Future<PartnerProfile> submitOnboarding({
    required String organization,
    Map<String, dynamic> data = const {},
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (_profile != null) throw Exception('Đã đăng ký đối tác');
    _profile = PartnerProfile(
      id: 'pp_mock_1',
      userId: 'me',
      organization: organization,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    return _profile!;
  }

  @override
  Future<PartnerOnboardingDraft> saveDraft(Map<String, dynamic> data) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return PartnerOnboardingDraft(
      id: 'pd_mock_${DateTime.now().millisecondsSinceEpoch}',
      userId: 'me',
      data: data,
      status: 'draft',
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<List<PartnerOnboardingDraft>> listDrafts() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [];
  }

  @override
  Future<List<PartnerActivity>> listActivities() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_activities);
  }

  @override
  Future<PartnerActivity> createActivity({
    required String title,
    String description = '',
    String city = '',
    String? placeId,
    int priceMinor = 0,
    String currency = 'VND',
    String category = '',
    int? durationMinutes,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = PartnerActivity(
      id: 'pa_mock_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      description: description,
      city: city,
      placeId: placeId,
      priceMinor: priceMinor,
      currency: currency,
      category: category,
      durationMinutes: durationMinutes,
    );
    _activities.insert(0, item);
    return item;
  }

  @override
  Future<List<PartnerHotel>> listHotels() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_hotels);
  }

  @override
  Future<List<PartnerProfile>> listOrganizations() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _profile == null ? const [] : [_profile!];
  }

  @override
  Future<List<Map<String, dynamic>>> listPlaces() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [];
  }

  @override
  Future<List<PartnerReview>> listReviews() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [];
  }

  @override
  Future<List<PartnerConversation>> listConversations() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [];
  }

  @override
  Future<List<PartnerTemplate>> listTemplates() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [
      PartnerTemplate(
        id: 'welcome',
        title: 'Chào mừng',
        text: 'Chào bạn, cảm ơn bạn đã quan tâm đến hoạt động của chúng tôi!',
      ),
      PartnerTemplate(
        id: 'confirm',
        title: 'Xác nhận đặt chỗ',
        text: 'Đặt chỗ của bạn đã được xác nhận. Hẹn gặp bạn tại điểm hẹn!',
      ),
      PartnerTemplate(
        id: 'thanks',
        title: 'Cảm ơn',
        text: 'Cảm ơn bạn đã sử dụng dịch vụ. Hẹn gặp lại bạn!',
      ),
    ];
  }

  @override
  Future<void> redeemOrder(String orderId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (orderId.trim().isEmpty) throw Exception('Nhập mã đơn đặt');
  }
}

class RemotePartnerRepository implements PartnerRepository {
  RemotePartnerRepository(this._dioClient);

  final DioClient _dioClient;

  /// 404 = chưa đăng ký → trả null thay vì ném lỗi.
  bool _isNotFound(DioException e) => e.response?.statusCode == 404;

  @override
  Future<PartnerProfile?> getProfile() async {
    try {
      final res = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.partner,
      );
      return PartnerProfile.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      if (_isNotFound(e)) return null;
      rethrow;
    }
  }

  @override
  Future<PartnerProfile?> getOnboardingStatus() async {
    try {
      final res = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.partnerOnboardingMe,
      );
      return PartnerProfile.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      if (_isNotFound(e)) return null;
      rethrow;
    }
  }

  @override
  Future<PartnerProfile> submitOnboarding({
    required String organization,
    Map<String, dynamic> data = const {},
  }) async {
    final payload = <String, dynamic>{'organization': organization};
    final merged = <String, dynamic>{...data, 'organization': organization};
    payload['data'] = merged;
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.partnerOnboarding,
      data: payload,
    );
    return PartnerProfile.fromJson(res.data ?? const {});
  }

  @override
  Future<PartnerOnboardingDraft> saveDraft(Map<String, dynamic> data) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.partnerOnboardingDrafts,
      data: {'data': data, 'status': 'draft'},
    );
    return PartnerOnboardingDraft.fromJson(res.data ?? const {});
  }

  @override
  Future<List<PartnerOnboardingDraft>> listDrafts() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerOnboardingDrafts,
      queryParameters: const {'limit': 20},
    );
    return _parseList(res.data, PartnerOnboardingDraft.fromJson);
  }

  @override
  Future<List<PartnerActivity>> listActivities() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerActivities,
      queryParameters: const {'limit': 50},
    );
    return _parseList(res.data, PartnerActivity.fromJson);
  }

  @override
  Future<PartnerActivity> createActivity({
    required String title,
    String description = '',
    String city = '',
    String? placeId,
    int priceMinor = 0,
    String currency = 'VND',
    String category = '',
    int? durationMinutes,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.partnerActivities,
      data: {
        'title': title,
        'description': description,
        'city': city,
        if (placeId != null) 'placeId': placeId,
        'priceMinor': priceMinor,
        'currency': currency,
        'category': category,
        if (durationMinutes != null) 'durationMinutes': durationMinutes,
        'images': const <String>[],
      },
    );
    return PartnerActivity.fromJson(res.data ?? const {});
  }

  @override
  Future<List<PartnerHotel>> listHotels() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerHotels,
      queryParameters: const {'limit': 50},
    );
    return _parseList(res.data, PartnerHotel.fromJson);
  }

  @override
  Future<List<PartnerProfile>> listOrganizations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerOrganizations,
    );
    return _parseList(res.data, PartnerProfile.fromJson);
  }

  @override
  Future<List<Map<String, dynamic>>> listPlaces() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerPlaces,
    );
    return _parseList(res.data, (m) => m);
  }

  @override
  Future<List<PartnerReview>> listReviews() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerReviews,
    );
    return _parseList(res.data, PartnerReview.fromJson);
  }

  @override
  Future<List<PartnerConversation>> listConversations() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerConversations,
      queryParameters: const {'limit': 50},
    );
    return _parseList(res.data, PartnerConversation.fromJson);
  }

  @override
  Future<List<PartnerTemplate>> listTemplates() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.partnerConversationTemplates,
    );
    return _parseList(res.data, PartnerTemplate.fromJson);
  }

  @override
  Future<void> redeemOrder(String orderId) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.partnerActivitiesRedeem,
      data: {'orderId': orderId},
    );
  }
}

final partnerRepositoryProvider = Provider<PartnerRepository>((ref) {
  if (EnvConfig.useMock) return MockPartnerRepository();
  return RemotePartnerRepository(ref.watch(dioClientProvider));
});
