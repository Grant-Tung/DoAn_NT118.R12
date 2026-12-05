import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/files/upload_mime.dart';
import '../../../core/network/dio_client.dart';

/// Hồ sơ của tôi — khớp UserProfileOut (schemas_auth_users.py):
/// UserOut + tripCount/checkinCount/reviewCount. Server KHÔNG trả
/// followers và KHÔNG trả hạng (rank) — hai số này không hiển thị
/// (xem MEMORY.md P1-5).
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

  UserProfile copyWith({
    String? displayName,
    String? bio,
    String? avatarUrl,
  }) => UserProfile(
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
  );
}

/// Trạng thái giới thiệu — khớp ReferralStatusOut (money.py).
/// Lưu ý: backend KHÔNG cộng sao thưởng khi nhập mã (số sao chưa biết).
class ReferralStatus {
  const ReferralStatus({
    this.myCode = '',
    this.invitedCount = 0,
    this.appliedCode,
    this.expiresAt,
  });

  factory ReferralStatus.fromJson(Map<String, dynamic> json) =>
      ReferralStatus(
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

  /// Hồ sơ công khai của người khác (cho deep link /goroute/u/{id}).
  /// Shape server là SUY LUẬN — UserProfile.fromJson chịu được field thiếu.
  Future<UserProfile> getPublicUser(String userId);
}

class MockProfileRepository implements ProfileRepository {
  UserProfile _profile = const UserProfile(
    id: 'u_demo_01',
    username: 'tung',
    displayName: 'Tùng Công (Grunt)',
    bio: 'Thích khám phá ẩm thực và cung đường đẹp Việt Nam',
    stars: 500,
    tripCount: 3,
    checkinCount: 12,
    reviewCount: 5,
    referralCode: 'TUNG2026',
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
    return UserProfile(
      id: userId,
      username: 'kimdidau',
      displayName: 'Kim Đi Đâu',
      bio: 'Đi đâu cũng được, miễn là đi.',
      tripCount: 12,
      checkinCount: 48,
      reviewCount: 9,
    );
  }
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
        contentType: uploadContentType(file.name.isNotEmpty ? file.name : 'avatar.jpg'),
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
