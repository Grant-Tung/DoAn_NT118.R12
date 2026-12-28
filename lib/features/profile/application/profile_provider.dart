import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/application/auth_provider.dart';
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
    // Theo dõi user hiện tại để khi đăng xuất / đổi tài khoản (vd tung
    // -> kimdidau), ProfileNotifier tự reset và tải lại đúng hồ sơ mới.
    ref.watch(authProvider.select((s) => s.user?.id));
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

/// Địa điểm cho tab "Đã lưu" trên Profile: địa điểm đã lưu thật lên
/// trước; mock mặc định chưa lưu gì nên bổ sung vài địa điểm mẫu nổi
/// bật để tab không trống khi demo (vẫn mở chi tiết thật).
final profileSavedPlacesProvider = FutureProvider<List<PlaceSummary>>((
  ref,
) async {
  final places = await ref.read(exploreRepositoryProvider).getPlaces();
  final result = places.where((p) => p.isSaved).toList();
  const pickIds = [
    'p_hue_1',
    'p_hanoi_1',
    'p_hoian_1',
    'p_sapa_1',
    'p_halong_1',
    'p_dalat_1',
  ];
  for (final id in pickIds) {
    if (result.length >= 6) break;
    for (final place in places) {
      if (place.id == id && !result.any((p) => p.id == id)) {
        result.add(place);
      }
    }
  }
  if (result.isEmpty) return places.take(6).toList();
  return result;
});

/// Quán ăn cho tab "Đã lưu": chọn các món mẫu nổi bật từ cùng nguồn
/// dữ liệu Explore, bấm mở chi tiết món thật (`/food/<id>`).
final profileSavedFoodsProvider = FutureProvider<List<FoodItem>>((ref) async {
  final foods = await ref.read(exploreRepositoryProvider).getFoods();
  const pickIds = ['f_hn_2', 'f_hn_5', 'f_dl_3', 'f_hn_3', 'f_hue_2'];
  final result = <FoodItem>[];
  for (final id in pickIds) {
    for (final food in foods) {
      if (food.id == id && !result.any((f) => f.id == id)) result.add(food);
    }
  }
  if (result.isEmpty) return foods.take(5).toList();
  return result;
});
