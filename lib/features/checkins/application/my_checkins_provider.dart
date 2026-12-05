import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/my_checkins_repository.dart';

/// State lịch sử check-in của tôi (`GET /v1/api/checkins/mine`).
///
/// WIRING (chưa áp dụng): tab "Check-in" trên Profile hiện chỉ có empty
/// state (xem MEMORY.md P1-5). File `lib/features/profile/**` thuộc
/// agent khác nên chưa nối vào đó — khi được phép, trong Profile thay
/// empty state bằng danh sách từ `myCheckinsProvider`:
///   `final checkins = ref.watch(myCheckinsProvider);`
class MyCheckinsState {
  const MyCheckinsState({
    this.checkins = const [],
    this.isLoading = false,
    this.error,
  });

  final List<MyCheckin> checkins;
  final bool isLoading;
  final String? error;

  MyCheckinsState copyWith({
    List<MyCheckin>? checkins,
    bool? isLoading,
    String? error,
  }) => MyCheckinsState(
    checkins: checkins ?? this.checkins,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class MyCheckinsNotifier extends Notifier<MyCheckinsState> {
  @override
  MyCheckinsState build() {
    Future.microtask(load);
    return const MyCheckinsState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final checkins = await ref
          .read(myCheckinsRepositoryProvider)
          .getMyCheckins();
      state = state.copyWith(checkins: checkins, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được lịch sử check-in: $e',
      );
    }
  }
}

final myCheckinsProvider =
    NotifierProvider<MyCheckinsNotifier, MyCheckinsState>(
      MyCheckinsNotifier.new,
    );
