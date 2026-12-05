/// Khớp tên class `User` và `UserDto` trong mục 6 đặc tả.
/// Lưu ý: tên field chi tiết chưa trích được từ binary AOT, tự thiết kế theo UI mục 4.11 & 13.3.
class UserDto {
  const UserDto({
    required this.id,
    required this.email,
    required this.displayName,
    required this.username,
    this.avatarUrl,
    this.bio,
    this.isPro = false,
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
  final int stars;
  final int aiCredits;

  factory UserDto.fromJson(Map<String, dynamic> json) => UserDto(
    id: json['id'] as String? ?? '',
    email: json['email'] as String? ?? '',
    displayName: json['displayName'] as String? ?? 'Bạn đồng hành',
    username: json['username'] as String? ?? 'ondetour_user',
    avatarUrl: json['avatarUrl'] as String?,
    bio: json['bio'] as String?,
    isPro: json['isPro'] as bool? ?? false,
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
  final int stars;
  final int aiCredits;

  factory User.fromJson(Map<String, dynamic> json) =>
      UserDto.fromJson(json).toDomain();
}
