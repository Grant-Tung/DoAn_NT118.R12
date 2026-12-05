import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_repository.dart';

/// Hồ sơ công khai của 1 người dùng khác (cho deep link /goroute/u/{id}).
final publicUserProvider =
    FutureProvider.family<UserProfile, String>((ref, userId) async {
  return ref.read(profileRepositoryProvider).getPublicUser(userId);
});
