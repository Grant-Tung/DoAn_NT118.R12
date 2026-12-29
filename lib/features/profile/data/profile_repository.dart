import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_images.dart';

/// Hồ sơ của tôi — khớp UserProfileOut:
/// UserOut + tripCount/checkinCount/reviewCount. Server KHÔNG trả
/// followers và KHÔNG trả hạng (rank) — hai số này không hiển thị
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    this.displayName = '',
    this.bio = '',
    this.avatarUrl = '',
    this.stars = 0,
    this.tripCount = 0,
    this.checkinCount = 0,
    this.reviewCount = 0,
    this.referralCode = '',
    this.coverImage = '',
    this.location = '',
    this.provinceCount = 0,
    this.postCount = 0,
    this.followerLabel = '',
    this.isVerified = false,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: (json['id'] as Object?)?.toString() ?? '',
    username: (json['username'] as String?) ?? '',
    displayName: (json['displayName'] as String?) ?? '',
    bio: (json['bio'] as String?) ?? '',
    avatarUrl: (json['avatarUrl'] as String?) ?? '',
    stars: (json['stars'] as num?)?.toInt() ?? 0,
    tripCount: (json['tripCount'] as num?)?.toInt() ?? 0,
    checkinCount: (json['checkinCount'] as num?)?.toInt() ?? 0,
    reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
    referralCode: (json['referralCode'] as String?) ?? '',
    coverImage: (json['coverImage'] as String?) ?? '',
    location: (json['location'] as String?) ?? '',
    provinceCount: (json['provinceCount'] as num?)?.toInt() ?? 0,
    postCount: (json['postCount'] as num?)?.toInt() ?? 0,
    followerLabel: (json['followerLabel'] as String?) ?? '',
    isVerified: json['isVerified'] as bool? ?? false,
  );

  final String id;
  final String username;
  final String displayName;
  final String bio;
  final String avatarUrl;
  final int stars;
  final int tripCount;
  final int checkinCount;
  final int reviewCount;
  final String referralCode;

  /// Ảnh bìa trang cá nhân (asset local hoặc URL). Rỗng = dùng ảnh mẫu.
  final String coverImage;

  /// Nơi sống hiển thị dưới tên, vd 'Hà Nội'.
  final String location;

  /// Số tỉnh đã đi (hiển thị ở card thống kê, chạm mở Passport).
  final int provinceCount;

  /// Số bài viết hiển thị ở card thống kê.
  final int postCount;

  /// Nhãn người theo dõi đã rút gọn, vd '1,8N'.
  final String followerLabel;

  /// Tích xanh cho tài khoản blogger mẫu.
  final bool isVerified;

  UserProfile copyWith({String? displayName, String? bio, String? avatarUrl}) =>
      UserProfile(
        id: id,
        username: username,
        displayName: displayName ?? this.displayName,
        bio: bio ?? this.bio,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        stars: stars,
        tripCount: tripCount,
        checkinCount: checkinCount,
        reviewCount: reviewCount,
        referralCode: referralCode,
        coverImage: coverImage,
        location: location,
        provinceCount: provinceCount,
        postCount: postCount,
        followerLabel: followerLabel,
        isVerified: isVerified,
      );
}

/// Trạng thái giới thiệu — khớp ReferralStatusOut.
/// Lưu ý: backend KHÔNG cộng sao thưởng khi nhập mã (số sao chưa áp dụng).
class ReferralStatus {
  const ReferralStatus({
    this.myCode = '',
    this.invitedCount = 0,
    this.appliedCode,
    this.expiresAt,
  });

  factory ReferralStatus.fromJson(Map<String, dynamic> json) => ReferralStatus(
    myCode: (json['code'] as String?) ?? '',
    invitedCount: (json['invitedCount'] as num?)?.toInt() ?? 0,
    appliedCode: json['appliedCode'] as String?,
    expiresAt: json['expiresAt'] as String?,
  );

  final String myCode;
  final int invitedCount;
  final String? appliedCode;
  final String? expiresAt;
}

/// Kết quả tìm user (dùng cho mời thành viên trip) — khớp UserOut.
class SearchedUser {
  const SearchedUser({
    required this.id,
    required this.username,
    this.displayName = '',
    this.avatarUrl = '',
  });

  factory SearchedUser.fromJson(Map<String, dynamic> json) => SearchedUser(
    id: (json['id'] as Object?)?.toString() ?? '',
    username: (json['username'] as String?) ?? '',
    displayName: (json['displayName'] as String?) ?? '',
    avatarUrl: (json['avatarUrl'] as String?) ?? '',
  );

  final String id;
  final String username;
  final String displayName;
  final String avatarUrl;
}

abstract interface class ProfileRepository {
  Future<UserProfile> getMyProfile();
  Future<UserProfile> updateProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
  });
  Future<UserProfile> uploadAvatar(XFile file);
  Future<ReferralStatus> getReferralStatus();
  Future<void> applyReferralCode(String code);
  Future<List<SearchedUser>> searchUsers(String query);

  /// Hồ sơ công khai của người khác (cho deep link /u/{id}).
  /// UserProfile.fromJson chịu được field thiếu.
  Future<UserProfile> getPublicUser(String userId);
}

class MockProfileRepository implements ProfileRepository {
  UserProfile _profile = const UserProfile(
    id: 'u_demo_01',
    username: 'congtung.di',
    displayName: 'Công Tùng',
    bio:
        'Hà Nội làm nhà, cuối tuần lại xách balo đi. Mê foodtour, '
        'săn mây và ghi lại chi phí thật cho từng chuyến.',
    avatarUrl: 'assets/images/profile_cong_tung.png',
    stars: 500,
    tripCount: 6,
    checkinCount: 12,
    reviewCount: 5,
    referralCode: 'TP-CONGTUNG',
    coverImage: AppImages.halong,
    location: 'Hà Nội',
    provinceCount: 14,
    postCount: 24,
    followerLabel: '1,8N',
    isVerified: true,
  );

  @override
  Future<UserProfile> getMyProfile() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _profile;
  }

  @override
  Future<UserProfile> updateProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _profile = _profile.copyWith(
      displayName: displayName,
      bio: bio,
      avatarUrl: avatarUrl,
    );
    return _profile;
  }

  @override
  Future<UserProfile> uploadAvatar(XFile file) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _profile = _profile.copyWith(avatarUrl: file.path);
    return _profile;
  }

  @override
  Future<ReferralStatus> getReferralStatus() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return ReferralStatus(myCode: _profile.referralCode, invitedCount: 2);
  }

  @override
  Future<void> applyReferralCode(String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  @override
  Future<List<SearchedUser>> searchUsers(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (query.trim().isEmpty) return const [];
    return [
      SearchedUser(
        id: 'u_search_1',
        username: query.trim(),
        displayName: 'Người dùng ${query.trim()}',
      ),
    ];
  }

  @override
  Future<UserProfile> getPublicUser(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return publicProfileForSlug(userId);
  }
}

/// Chuẩn hóa id/slug tác giả từ Feed/Chat: bỏ '@', viết thường, bỏ
/// khoảng trắng và ký tự lạ (giữ dấu chấm cho 'congtung.di').
String normalizeProfileSlug(String raw) {
  final cleaned = raw
      .trim()
      .toLowerCase()
      .replaceAll('@', '')
      .replaceAll(RegExp(r'[^a-z0-9.]'), '');
  return cleaned.replaceAll(RegExp(r'^\.+|\.+$'), '');
}

/// Hồ sơ blogger mẫu theo slug tác giả (dữ liệu demo offline).
/// Slug lạ vẫn trả một blogger mẫu hợp lý suy từ id, không trắng/lỗi.
/// 'u1' giữ tương thích deep link/test cũ: ra Kim Đi Đâu.
UserProfile publicProfileForSlug(String rawId) {
  final slug = normalizeProfileSlug(rawId);
  const authors = <String, UserProfile>{
    'kimdidau': UserProfile(
      id: 'kimdidau',
      username: 'kimdidau',
      displayName: 'Kim Đi Đâu',
      bio:
          'Đi đâu cũng được, miễn là đi. Chuyên lịch trình gọn, '
          'chi phí rõ ràng cho người mới bắt đầu.',
      avatarUrl: AppImages.woman2,
      tripCount: 12,
      checkinCount: 48,
      reviewCount: 9,
      coverImage: AppImages.hueTemple,
      location: 'Huế',
      provinceCount: 21,
      postCount: 36,
      followerLabel: '12,4N',
      isVerified: true,
    ),
    'matchaa': UserProfile(
      id: 'matchaa',
      username: 'matchaa',
      displayName: 'Matchaa',
      bio:
          'Săn mây, cắm trại và cà phê ngon trên những cung đường '
          'cao nguyên. Đi chậm để ngắm kỹ hơn.',
      avatarUrl: AppImages.man3,
      tripCount: 8,
      checkinCount: 31,
      reviewCount: 7,
      coverImage: AppImages.mountainClouds,
      location: 'Đà Lạt',
      provinceCount: 16,
      postCount: 28,
      followerLabel: '8,2N',
      isVerified: true,
    ),
    'maya': UserProfile(
      id: 'maya',
      username: 'maya.food',
      displayName: 'Maya',
      bio:
          'Foodtour là chính, check-in là phụ. Ăn thử trước, '
          'ghi lại giá và vị thật cho mọi người.',
      avatarUrl: AppImages.woman1,
      tripCount: 7,
      checkinCount: 42,
      reviewCount: 15,
      coverImage: AppImages.hanoiOld,
      location: 'Hà Nội',
      provinceCount: 11,
      postCount: 31,
      followerLabel: '9,6N',
      isVerified: true,
    ),
    'linsie': UserProfile(
      id: 'linsie',
      username: 'linsie',
      displayName: 'Linsie',
      bio:
          'Thích phố cổ, đèn lồng và những quán nhỏ ít người biết. '
          'Mỗi chuyến đi là một cuốn sổ tay mới.',
      avatarUrl: AppImages.woman4,
      tripCount: 6,
      checkinCount: 26,
      reviewCount: 8,
      coverImage: AppImages.hoiAnLanterns,
      location: 'Hội An',
      provinceCount: 13,
      postCount: 22,
      followerLabel: '5,1N',
      isVerified: true,
    ),
    'nhungocnguyen': UserProfile(
      id: 'nhungocnguyen',
      username: 'nhungoc',
      displayName: 'Nhu Ngoc Nguyen',
      bio:
          'Cắm trại giữa rừng, cà phê trứng buổi sáng và những '
          'góc chụp không cần filter.',
      avatarUrl: AppImages.woman3,
      tripCount: 9,
      checkinCount: 35,
      reviewCount: 11,
      coverImage: AppImages.camping,
      location: 'Đà Lạt',
      provinceCount: 18,
      postCount: 34,
      followerLabel: '10,3N',
      isVerified: true,
    ),
    'alexanartist': UserProfile(
      id: 'alexanartist',
      username: 'alexanartist',
      displayName: 'alexanartist',
      bio:
          'Vẽ lại những nơi mình đi qua. Hội An mùa đèn lồng '
          'là nguồn cảm hứng chưa bao giờ cạn.',
      avatarUrl: AppImages.man1,
      tripCount: 5,
      checkinCount: 19,
      reviewCount: 6,
      coverImage: AppImages.hoiAnTown,
      location: 'Đà Nẵng',
      provinceCount: 10,
      postCount: 19,
      followerLabel: '4,7N',
      isVerified: false,
    ),
    'nghia0183': UserProfile(
      id: 'nghia0183',
      username: 'nghia0183',
      displayName: 'Nghia0183',
      bio:
          'Chạy xe dọc biển miền Trung, dừng ở đâu ăn ngon ở đó. '
          'Lịch trình linh hoạt, ngân sách sinh viên.',
      avatarUrl: AppImages.man2,
      tripCount: 6,
      checkinCount: 24,
      reviewCount: 5,
      coverImage: AppImages.daNangBeach,
      location: 'Quảng Trị',
      provinceCount: 12,
      postCount: 17,
      followerLabel: '3,9N',
      isVerified: false,
    ),
    'congtung.di': UserProfile(
      id: 'congtung.di',
      username: 'congtung.di',
      displayName: 'Công Tùng',
      bio:
          'Hà Nội làm nhà, cuối tuần lại xách balo đi. Mê foodtour, '
          'săn mây và ghi lại chi phí thật cho từng chuyến.',
      avatarUrl: AppImages.profileCongTung,
      tripCount: 6,
      checkinCount: 12,
      reviewCount: 5,
      coverImage: AppImages.halong,
      location: 'Hà Nội',
      provinceCount: 14,
      postCount: 24,
      followerLabel: '1,8N',
      isVerified: true,
    ),
  };
  // Alias: handle trên Feed ('@nhungoc', '@maya.food') và id cũ 'u1'.
  final key = switch (slug) {
    'u1' || '' || 'kim' => 'kimdidau',
    'nhungoc' => 'nhungocnguyen',
    'maya.food' || 'mayafood' => 'maya',
    'congtungdi' || 'congtung' => 'congtung.di',
    _ => slug,
  };
  final known = authors[key];
  if (known != null) return known;

  // Blogger mẫu cho id lạ: tên/handle suy từ id, ảnh xoay theo hash.
  const avatars = [
    AppImages.woman1,
    AppImages.man1,
    AppImages.woman2,
    AppImages.man2,
    AppImages.woman3,
    AppImages.man3,
    AppImages.woman4,
  ];
  const covers = [
    AppImages.halong,
    AppImages.saPaTerraces,
    AppImages.hoiAnLanterns,
    AppImages.goldenBridge,
    AppImages.ninhBinh,
    AppImages.haGiang,
  ];
  const cities = ['Hà Nội', 'Đà Nẵng', 'Huế', 'Đà Lạt', 'Sài Gòn'];
  final seed = slug.codeUnits.fold<int>(0, (a, c) => a + c);
  final pretty = slug
      .replaceAll('.', ' ')
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
  return UserProfile(
    id: rawId,
    username: slug,
    displayName: pretty.isEmpty ? 'Travel Blogger' : pretty,
    bio:
        'Chia sẻ lịch trình, quán ngon và chi phí thật cho những '
        'chuyến đi khắp Việt Nam.',
    avatarUrl: avatars[seed % avatars.length],
    tripCount: 4 + seed % 7,
    checkinCount: 12 + seed % 30,
    reviewCount: 3 + seed % 9,
    coverImage: covers[seed % covers.length],
    location: cities[seed % cities.length],
    provinceCount: 6 + seed % 15,
    postCount: 12 + seed % 20,
    followerLabel: '${1 + seed % 8},${seed % 10}N',
  );
}

class RemoteProfileRepository implements ProfileRepository {
  RemoteProfileRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<UserProfile> getMyProfile() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.usersMe,
    );
    return UserProfile.fromJson(res.data ?? const {});
  }

  @override
  Future<UserProfile> updateProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
  }) async {
    final data = <String, dynamic>{};
    if (displayName != null) data['displayName'] = displayName;
    if (bio != null) data['bio'] = bio;
    if (avatarUrl != null) data['avatarUrl'] = avatarUrl;
    final res = await _dioClient.dio.patch<Map<String, dynamic>>(
      ApiConfig.usersMe,
      data: data,
    );
    return UserProfile.fromJson(res.data ?? const {});
  }

  @override
  Future<UserProfile> uploadAvatar(XFile file) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.name.isNotEmpty ? file.name : 'avatar.jpg',
        contentType: uploadContentType(
          file.name.isNotEmpty ? file.name : 'avatar.jpg',
        ),
      ),
    });
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.usersMeAvatar,
      data: form,
    );
    return UserProfile.fromJson(res.data ?? const {});
  }

  @override
  Future<ReferralStatus> getReferralStatus() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.referralsStatus,
    );
    return ReferralStatus.fromJson(res.data ?? const {});
  }

  @override
  Future<void> applyReferralCode(String code) async {
    await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.referralsApply,
      data: {'code': code},
    );
  }

  @override
  Future<List<SearchedUser>> searchUsers(String query) async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.usersSearch,
      queryParameters: {'q': query, 'limit': 20},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SearchedUser.fromJson)
        .toList();
  }

  @override
  Future<UserProfile> getPublicUser(String userId) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      '${ApiConfig.publicUsers}/$userId',
    );
    return UserProfile.fromJson(res.data ?? const {});
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  if (EnvConfig.useMock) return MockProfileRepository();
  return RemoteProfileRepository(ref.watch(dioClientProvider));
});
