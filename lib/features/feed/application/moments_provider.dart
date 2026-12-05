import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/moments_models.dart';
import '../data/moments_repository.dart';

class MomentsState {
  const MomentsState({
    this.moments = const [],
    this.isLoading = false,
    this.error,
  });

  final List<Moment> moments;
  final bool isLoading;
  final String? error;

  MomentsState copyWith({
    List<Moment>? moments,
    bool? isLoading,
    String? error,
  }) => MomentsState(
    moments: moments ?? this.moments,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class MomentsNotifier extends Notifier<MomentsState> {
  @override
  MomentsState build() {
    Future.microtask(load);
    return const MomentsState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final moments = await ref
          .read(momentsRepositoryProvider)
          .getMoments();
      state = state.copyWith(moments: moments, isLoading: false);
      // Đánh dấu đã xem — lỗi thì bỏ qua, không chặn hiển thị.
      try {
        await ref.read(momentsRepositoryProvider).markMomentsRead();
      } catch (_) {}
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được moments: $e',
      );
    }
  }
}

final momentsProvider = NotifierProvider<MomentsNotifier, MomentsState>(
  MomentsNotifier.new,
);
