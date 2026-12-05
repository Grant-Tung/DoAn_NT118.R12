import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/subscription_models.dart';
import '../data/subscription_repository.dart';

class SubscriptionState {
  const SubscriptionState({
    this.summary,
    this.isLoading = false,
    this.error,
  });

  final SubscriptionSummary? summary;
  final bool isLoading;
  final String? error;

  SubscriptionState copyWith({
    SubscriptionSummary? summary,
    bool? isLoading,
    String? error,
  }) => SubscriptionState(
    summary: summary ?? this.summary,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class SubscriptionNotifier extends Notifier<SubscriptionState> {
  @override
  SubscriptionState build() {
    Future.microtask(load);
    return const SubscriptionState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final summary = await ref
          .read(subscriptionRepositoryProvider)
          .getSubscription();
      state = state.copyWith(summary: summary, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được gói PRO: $e',
      );
    }
  }
}

final subscriptionProvider =
    NotifierProvider<SubscriptionNotifier, SubscriptionState>(
      SubscriptionNotifier.new,
    );
