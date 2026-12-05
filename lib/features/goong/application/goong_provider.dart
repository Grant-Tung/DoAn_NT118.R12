import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/goong_models.dart';
import '../data/goong_repository.dart';

class GoongState {
  const GoongState({
    this.suggestions = const [],
    this.isLoading = false,
    this.error,
  });

  final List<GoongSuggestion> suggestions;
  final bool isLoading;
  final String? error;

  GoongState copyWith({
    List<GoongSuggestion>? suggestions,
    bool? isLoading,
    String? error,
  }) => GoongState(
    suggestions: suggestions ?? this.suggestions,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

/// Gợi ý địa điểm qua Goong proxy, có debounce 300ms để không gọi API
/// theo từng ký tự người dùng gõ.
class GoongNotifier extends Notifier<GoongState> {
  Timer? _debounce;

  @override
  GoongState build() {
    ref.onDispose(() => _debounce?.cancel());
    return const GoongState();
  }

  void suggest(String query) {
    _debounce?.cancel();
    final q = query.trim();
    if (q.isEmpty) {
      state = state.copyWith(suggestions: const [], error: null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      state = state.copyWith(isLoading: true, error: null);
      try {
        final items = await ref
            .read(goongRepositoryProvider)
            .autocomplete(q);
        state = state.copyWith(suggestions: items, isLoading: false);
      } catch (_) {
        // Gợi ý chỉ là tính năng phụ — lỗi thì ẩn đi, không chặn luồng chính.
        state = state.copyWith(suggestions: const [], isLoading: false);
      }
    });
  }

  void clear() {
    _debounce?.cancel();
    state = const GoongState();
  }
}

final goongProvider = NotifierProvider<GoongNotifier, GoongState>(
  GoongNotifier.new,
);
