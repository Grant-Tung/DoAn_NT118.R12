import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import 'user_model.dart';

abstract interface class AuthRepository {
  Future<User> loginWithEmail({
    required String email,
    required String password,
  });
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  });
  Future<User> loginWithGoogle();
  Future<User?> restoreSession();
  Future<void> logout();
}

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._secureStorage);

  final SecureStorageService _secureStorage;

  static const _mockUser = User(
    id: 'u_mock_01',
    email: 'traveler@ondetour.app',
    displayName: 'Minh Anh',
    username: 'minhanh.travel',
    bio: 'Thích khám phá ẩm thực và cung đường đẹp Việt Nam',
    isPro: false,
    stars: 0,
    aiCredits: 500,
  );

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await _secureStorage.saveTokens(
      accessToken: 'mock_access_token',
      refreshToken: 'mock_refresh_token',
    );
    return User(
      id: _mockUser.id,
      email: email,
      displayName: email.split('@').first,
      username: email.split('@').first.toLowerCase(),
      bio: _mockUser.bio,
      stars: _mockUser.stars,
      aiCredits: _mockUser.aiCredits,
    );
  }

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await _secureStorage.saveTokens(
      accessToken: 'mock_access_token',
      refreshToken: 'mock_refresh_token',
    );
    return User(
      id: _mockUser.id,
      email: email,
      displayName: displayName,
      username: email.split('@').first.toLowerCase(),
      stars: 0,
      aiCredits: 500,
    );
  }

  @override
  Future<User> loginWithGoogle() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await _secureStorage.saveTokens(
      accessToken: 'mock_google_access_token',
      refreshToken: 'mock_google_refresh_token',
    );
    return _mockUser;
  }

  @override
  Future<User?> restoreSession() async {
    final token = await _secureStorage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    return _mockUser;
  }

  @override
  Future<void> logout() => _secureStorage.clearTokens();
}

class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository(this._dioClient, this._secureStorage);

  final DioClient _dioClient;
  final SecureStorageService _secureStorage;

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authLogin,
      data: {'email': email, 'password': password},
    );
    final data = res.data ?? <String, dynamic>{};
    await _secureStorage.saveTokens(
      accessToken: data['accessToken'] as String? ?? '',
      refreshToken: data['refreshToken'] as String? ?? '',
    );
    return UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
  }

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authRegister,
      data: {'displayName': displayName, 'email': email, 'password': password},
    );
    final data = res.data ?? <String, dynamic>{};
    await _secureStorage.saveTokens(
      accessToken: data['accessToken'] as String? ?? '',
      refreshToken: data['refreshToken'] as String? ?? '',
    );
    return UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
  }

  @override
  Future<User> loginWithGoogle() async {
    // shortcut: tích hợp GoogleSignIn SDK thật khi cấu hình OAuth web client id
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authGoogle,
    );
    final data = res.data ?? <String, dynamic>{};
    await _secureStorage.saveTokens(
      accessToken: data['accessToken'] as String? ?? '',
      refreshToken: data['refreshToken'] as String? ?? '',
    );
    return UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
  }

  @override
  Future<User?> restoreSession() async {
    final token = await _secureStorage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.usersMe,
    );
    return UserDto.fromJson(res.data ?? <String, dynamic>{}).toDomain();
  }

  @override
  Future<void> logout() async {
    try {
      await _dioClient.dio.post<void>(ApiConfig.authLogout);
    } finally {
      await _secureStorage.clearTokens();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final storage = ref.watch(secureStorageProvider);
  if (EnvConfig.useMock) {
    return MockAuthRepository(storage);
  }
  return RemoteAuthRepository(ref.watch(dioClientProvider), storage);
});
