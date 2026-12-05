import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'subscription_models.dart';

abstract interface class SubscriptionRepository {
  /// Gói PRO hiện tại của tôi.
  Future<SubscriptionSummary> getSubscription();
}

class MockSubscriptionRepository implements SubscriptionRepository {
  @override
  Future<SubscriptionSummary> getSubscription() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const SubscriptionSummary(isPro: false);
  }
}

class RemoteSubscriptionRepository implements SubscriptionRepository {
  RemoteSubscriptionRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<SubscriptionSummary> getSubscription() async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.meSubscription,
    );
    return SubscriptionSummary.fromJson(res.data ?? const {});
  }
}

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((
  ref,
) {
  if (EnvConfig.useMock) return MockSubscriptionRepository();
  return RemoteSubscriptionRepository(ref.watch(dioClientProvider));
});
