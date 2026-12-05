import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../explore/data/explore_models.dart';
import '../../explore/data/explore_repository.dart';
import '../data/profile_repository.dart';

class ProfileState {
  const ProfileState({
    this.profile,
    this.referralStatus,
    this.isLoading = false,
    this.error,
  });

  final UserProfile? profile;
  final ReferralStatus? referralStatus;
  final bool isLoading;
  final String? error;

  ProfileState copyWith({
    UserProfile? profile,
    ReferralStatus? referralStatus,
    bool? isLoading,
    String? error,
  }) => ProfileState(
    profile: profile ?? this.profile,
    referralStatus: referralStatus ?? this.referralStatus,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class ProfileNotifier extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    Future.microtask(load);
    return const ProfileState();
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true);
    try {
      final repo = ref.read(profileRepositoryProvider);
      final profile = await repo.getMyProfile();
      ReferralStatus? referral;
      try {
        referral = await repo.getReferralStatus();
      } catch (_) {}
      state = state.copyWith(
        profile: profile,
        referralStatus: referral,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Trả về true nếu lưu thành công.
  Future<bool> updateProfile({String? displayName, String? bio}) async {
    try {
      final updated = await ref
          .read(profileRepositoryProvider)
          .updateProfile(displayName: displayName, bio: bio);
      state = state.copyWith(profile: updated);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Trả về true nếu đổi avatar thành công.
  Future<bool> uploadAvatar(XFile file) async {
    try {
      final updated = await ref
          .read(profileRepositoryProvider)
          .uploadAvatar(file);
      state = state.copyWith(profile: updated);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Trả về null nếu thành công, thông báo lỗi nếu thất bại.
  Future<String?> applyReferralCode(String code) async {
    try {
      await ref.read(profileRepositoryProvider).applyReferralCode(code);
      await load();
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<List<SearchedUser>> searchUsers(String query) async {
    try {
      return await ref.read(profileRepositoryProvider).searchUsers(query);
    } catch (_) {
      return const [];
    }
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, ProfileState>(
  ProfileNotifier.new,
);

/// Địa điểm đã lưu của tôi (dùng cho tab "Đã lưu" trên Profile).
/// Lấy từ danh sách địa điểm và lọc `isSaved` — backend đánh dấu đã lưu
/// qua GET /saved-places/recent khi tải danh sách (xem ExploreRepository).
final savedPlacesProvider = FutureProvider<List<PlaceSummary>>((ref) async {
  final places = await ref.read(exploreRepositoryProvider).getPlaces();
  return places.where((p) => p.isSaved).toList();
});
