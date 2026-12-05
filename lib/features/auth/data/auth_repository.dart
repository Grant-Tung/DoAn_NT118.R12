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

  /// Còn token access lưu local không (để splash quyết định fallback
  /// chế độ khách khi khôi phục phiên lỗi — xem AuthNotifier).
  Future<bool> hasStoredToken();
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
  Future<bool> hasStoredToken() async {
    final token = await _secureStorage.getAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<void> logout() => _secureStorage.clearTokens();
}

class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository(this._dioClient, this._secureStorage);

  final DioClient _dioClient;
  final SecureStorageService _secureStorage;

  /// Bóc envelope backend-full {"ok": true, "data": {...}} -> {...}.
  /// JSON phẳng (không có key "data") giữ nguyên. DioClient đã bóc
  /// sẵn ở onResponse, helper này là lớp phòng thủ cho trường hợp
  /// response đi đường khác.
  static Map<String, dynamic> _unwrap(Map<String, dynamic>? map) {
    if (map == null) return <String, dynamic>{};
    final data = map['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return map;
  }

  /// Chỉ lưu token khi cả 2 đều không rỗng — không ghi đè token tốt
  /// bằng chuỗi rỗng khi backend trả thiếu field.
  Future<void> _saveTokensIfPresent(Map<String, dynamic> data) async {
    final access = data['accessToken'] as String?;
    final refresh = data['refreshToken'] as String?;
    if (access != null &&
        access.isNotEmpty &&
        refresh != null &&
        refresh.isNotEmpty) {
      await _secureStorage.saveTokens(
        accessToken: access,
        refreshToken: refresh,
      );
    }
  }

  Future<User> _enrichBalances(User base) async {
    var stars = base.stars;
    var credits = base.aiCredits;
    try {
      final sRes = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.meStars,
      );
      stars = (sRes.data?['balance'] as num?)?.toInt() ?? stars;
    } catch (_) {}
    try {
      final cRes = await _dioClient.dio.get<Map<String, dynamic>>(
        ApiConfig.meAiCredits,
      );
      credits = (cRes.data?['balance'] as num?)?.toInt() ?? credits;
    } catch (_) {}
    return User(
      id: base.id,
      email: base.email,
      displayName: base.displayName,
      username: base.username,
      avatarUrl: base.avatarUrl,
      bio: base.bio,
      isPro: base.isPro,
      stars: stars,
      aiCredits: credits,
    );
  }

  String _normalizeLoginEmail(String raw) {
    final trimmed = raw.trim().toLowerCase();
    return trimmed.contains('@') ? trimmed : '$trimmed@demo.local';
  }

  @override
  Future<User> loginWithEmail({
    required String email,
    required String password,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authLogin,
      data: {'email': _normalizeLoginEmail(email), 'password': password},
    );
    final data = _unwrap(res.data);
    await _saveTokensIfPresent(data);
    final user = UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
    return _enrichBalances(user);
  }

  @override
  Future<User> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final cleanEmail = _normalizeLoginEmail(email);
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authRegister,
      data: {
        'displayName': displayName,
        'username': cleanEmail.split('@').first,
        'email': cleanEmail,
        'password': password,
      },
    );
    final data = _unwrap(res.data);
    await _saveTokensIfPresent(data);
    final user = UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
    return _enrichBalances(user);
  }

  @override
  Future<User> loginWithGoogle() async {
    // shortcut: tích hợp GoogleSignIn SDK thật khi cấu hình OAuth web client id
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.authGoogle,
      data: const {
        'idToken': 'demo-google-token',
        'email': 'tung@demo.local',
        'displayName': 'Tùng Công (Grunt)',
      },
    );
    final data = _unwrap(res.data);
    await _saveTokensIfPresent(data);
    final user = UserDto.fromJson(
      data['user'] as Map<String, dynamic>? ?? data,
    ).toDomain();
    return _enrichBalances(user);
  }

  /// Timeout riêng cho lần gọi khôi phục phiên (~5s): backend không
  /// reachable thì trả null sau 5s thay vì treo tới timeout mặc định
  /// của Dio (15s connect / 20s receive) rồi throw làm kẹt splash.
  /// Bọc CẢ enrichment (2 GET số dư) trong cùng timeout để trường hợp
  /// xấu nhất cũng không vượt 5s. Không xóa token đã lưu.
  static const _restoreTimeout = Duration(seconds: 5);

  @override
  Future<User?> restoreSession() async {
    try {
      return await _restoreSessionInner().timeout(_restoreTimeout);
    } catch (_) {
      // Backend không reachable / timeout / token lỗi: không throw.
      return null;
    }
  }

  Future<User?> _restoreSessionInner() async {
    final token = await _secureStorage.getAccessToken();
    if (token == null || token.isEmpty) return null;
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.usersMe,
    );
    final user = UserDto.fromJson(_unwrap(res.data)).toDomain();
    return _enrichBalances(user);
  }

  @override
  Future<bool> hasStoredToken() async {
    final token = await _secureStorage.getAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<void> logout() async {
    final refresh = await _secureStorage.getRefreshToken();
    try {
      await _dioClient.dio.post<void>(
        ApiConfig.authLogout,
        data: {if (refresh != null && refresh.isNotEmpty) 'refreshToken': refresh},
      );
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
