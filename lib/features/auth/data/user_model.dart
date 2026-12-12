/// Model người dùng (`User` / `UserDto`).
class UserDto {
  const UserDto({
    required this.id,
    required this.email,
    required this.displayName,
    required this.username,
    this.avatarUrl,
    this.bio,
    this.isPro = false,
    this.role = 'user',
    this.stars = 0,
    this.aiCredits = 500,
  });

  final String id;
  final String email;
  final String displayName;
  final String username;
  final String? avatarUrl;
  final String? bio;
  final bool isPro;
  // Vai trò toàn app: "user" (mặc định) / "admin". Admin chỉ demo: được
  // sửa mô tả + ảnh địa điểm. Server cũ chưa trả field này -> "user".
  final String role;
  final int stars;
  final int aiCredits;

  bool get isAdmin => role == 'admin';

  factory UserDto.fromJson(Map<String, dynamic> json) => UserDto(
    id: json['id'] as String? ?? '',
    email: json['email'] as String? ?? '',
    displayName: json['displayName'] as String? ?? 'Bạn đồng hành',
    username: json['username'] as String? ?? 'congtung.di',
    avatarUrl: json['avatarUrl'] as String?,
    bio: json['bio'] as String?,
    isPro: json['isPro'] as bool? ?? false,
    role: json['role'] as String? ?? 'user',
    stars: json['stars'] as int? ?? 0,
    aiCredits: json['aiCredits'] as int? ?? 500,
  );

  User toDomain() => User(
    id: id,
    email: email,
    displayName: displayName,
    username: username,
    avatarUrl: avatarUrl,
    bio: bio,
    isPro: isPro,
    role: role,
    stars: stars,
    aiCredits: aiCredits,
  );
}

class User {
  const User({
    required this.id,
    required this.email,
    required this.displayName,
    required this.username,
    this.avatarUrl,
    this.bio,
    this.isPro = false,
    this.role = 'user',
    this.stars = 0,
    this.aiCredits = 500,
  });

  final String id;
  final String email;
  final String displayName;
  final String username;
  final String? avatarUrl;
  final String? bio;
  final bool isPro;
  final String role;
  final int stars;
  final int aiCredits;

  /// true khi tài khoản là admin demo (được sửa mô tả + ảnh địa điểm).
  bool get isAdmin => role == 'admin';

  factory User.fromJson(Map<String, dynamic> json) =>
      UserDto.fromJson(json).toDomain();

  /// Lưu phiên đăng nhập bền trong SharedPreferences (xem PrefsService):
  /// mở lại app sau khi hệ thống giết tiến trình vẫn giữ tài khoản,
  /// không phụ thuộc secure storage vốn dễ hỏng khi cài lại app.
  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'username': username,
    'avatarUrl': avatarUrl,
    'bio': bio,
    'isPro': isPro,
    'role': role,
    'stars': stars,
    'aiCredits': aiCredits,
  };
}
