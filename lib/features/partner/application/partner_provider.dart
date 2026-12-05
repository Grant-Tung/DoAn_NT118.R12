import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../marketplace/data/marketplace_models.dart';
import '../data/partner_models.dart';
import '../data/partner_repository.dart';

class PartnerState {
  const PartnerState({
    this.profile,
    this.activities = const [],
    this.hotels = const [],
    this.conversations = const [],
    this.templates = const [],
    this.reviews = const [],
    this.isLoading = false,
    this.error,
  });

  /// null = chưa đăng ký đối tác (server trả 404).
  final PartnerProfile? profile;
  final List<PartnerActivity> activities;
  final List<PartnerHotel> hotels;
  final List<PartnerConversation> conversations;
  final List<PartnerTemplate> templates;
  final List<PartnerReview> reviews;
  final bool isLoading;
  final String? error;

  bool get isPartner => profile != null;
  bool get isApproved => profile?.isApproved ?? false;

  PartnerState copyWith({
    PartnerProfile? profile,
    bool profileSet = false,
    List<PartnerActivity>? activities,
    List<PartnerHotel>? hotels,
    List<PartnerConversation>? conversations,
    List<PartnerTemplate>? templates,
    List<PartnerReview>? reviews,
    bool? isLoading,
    String? error,
  }) => PartnerState(
    profile: profileSet ? profile : this.profile,
    activities: activities ?? this.activities,
    hotels: hotels ?? this.hotels,
    conversations: conversations ?? this.conversations,
    templates: templates ?? this.templates,
    reviews: reviews ?? this.reviews,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class PartnerNotifier extends Notifier<PartnerState> {
  @override
  PartnerState build() {
    Future.microtask(loadAll);
    return const PartnerState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(partnerRepositoryProvider);
    try {
      final profile = await repo.getProfile();
      var activities = const <PartnerActivity>[];
      var hotels = const <PartnerHotel>[];
      var conversations = const <PartnerConversation>[];
      var templates = const <PartnerTemplate>[];
      var reviews = const <PartnerReview>[];
      if (profile != null) {
        activities = await repo.listActivities();
        hotels = await repo.listHotels();
        conversations = await repo.listConversations();
        templates = await repo.listTemplates();
        reviews = await repo.listReviews();
      }
      state = state.copyWith(
        profile: profile,
        profileSet: true,
        activities: activities,
        hotels: hotels,
        conversations: conversations,
        templates: templates,
        reviews: reviews,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được trang đối tác: $e',
      );
    }
  }

  /// Gửi đăng ký đối tác. Trả về thông báo lỗi (null khi thành công).
  Future<String?> submitOnboarding({
    required String organization,
    Map<String, dynamic> data = const {},
  }) async {
    final repo = ref.read(partnerRepositoryProvider);
    try {
      final profile = await repo.submitOnboarding(
        organization: organization,
        data: data,
      );
      state = state.copyWith(profile: profile, profileSet: true);
      await loadAll();
      return null;
    } catch (e) {
      return 'Gửi đăng ký thất bại: $e';
    }
  }

  /// Tạo hoạt động mới (chỉ partner đã approved). Trả về lỗi nếu có.
  Future<String?> createActivity({
    required String title,
    String description = '',
    String city = '',
    int priceMinor = 0,
    String category = '',
    int? durationMinutes,
  }) async {
    final repo = ref.read(partnerRepositoryProvider);
    try {
      final item = await repo.createActivity(
        title: title,
        description: description,
        city: city,
        priceMinor: priceMinor,
        category: category,
        durationMinutes: durationMinutes,
      );
      state = state.copyWith(activities: [item, ...state.activities]);
      return null;
    } catch (e) {
      return 'Tạo hoạt động thất bại: $e';
    }
  }

  /// Xác nhận khách đã dùng đơn. Trả về lỗi nếu có.
  Future<String?> redeemOrder(String orderId) async {
    final repo = ref.read(partnerRepositoryProvider);
    try {
      await repo.redeemOrder(orderId);
      return null;
    } catch (e) {
      return 'Xác nhận đơn thất bại: $e';
    }
  }
}

final partnerProvider =
    NotifierProvider<PartnerNotifier, PartnerState>(PartnerNotifier.new);
