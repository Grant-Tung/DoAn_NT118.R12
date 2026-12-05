import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home_widget/data/home_widget_service.dart';
import '../data/stars_models.dart';
import '../data/stars_repository.dart';

class StarsState {
  const StarsState({
    this.stars,
    this.credits,
    this.creditTransactions = const [],
    this.isLoading = false,
    this.error,
  });

  final StarWallet? stars;
  final AiCreditWallet? credits;
  final List<AiCreditTransaction> creditTransactions;
  final bool isLoading;
  final String? error;

  StarsState copyWith({
    StarWallet? stars,
    AiCreditWallet? credits,
    List<AiCreditTransaction>? creditTransactions,
    bool? isLoading,
    String? error,
  }) => StarsState(
    stars: stars ?? this.stars,
    credits: credits ?? this.credits,
    creditTransactions: creditTransactions ?? this.creditTransactions,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class StarsNotifier extends Notifier<StarsState> {
  @override
  StarsState build() {
    Future.microtask(loadAll);
    return const StarsState(isLoading: true);
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(starsRepositoryProvider);
    try {
      final stars = await repo.getStars();
      final credits = await repo.getAiCredits();
      final creditTx = await repo.getAiCreditTransactions();
      state = state.copyWith(
        stars: stars,
        credits: credits,
        creditTransactions: creditTx,
        isLoading: false,
      );
      // P2-4: đẩy số sao lên widget màn hình chính Android.
      unawaited(
        ref.read(homeWidgetServiceProvider).updateStars(stars.balance),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được ví sao: $e',
      );
    }
  }

  /// Đổi sao. Trả về thông báo lỗi (null khi thành công).
  Future<String?> exchangeStars(int amount) async {
    final repo = ref.read(starsRepositoryProvider);
    try {
      final result = await repo.exchangeStars(amount);
      final current = state.stars;
      if (current != null) {
        state = state.copyWith(
          stars: StarWallet(
            balance: result.balance,
            transactions: [
              StarTransaction(
                id: 'ex_${DateTime.now().millisecondsSinceEpoch}',
                amount: -amount,
                reason: 'exchange',
                createdAt: DateTime.now(),
              ),
              ...current.transactions,
            ],
            total: current.total + 1,
          ),
        );
      }
      return null;
    } catch (e) {
      return 'Đổi sao thất bại: $e';
    }
  }
}

final starsProvider = NotifierProvider<StarsNotifier, StarsState>(
  StarsNotifier.new,
);
