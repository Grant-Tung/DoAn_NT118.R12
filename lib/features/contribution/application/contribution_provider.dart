import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/contribution_models.dart';
import '../data/contribution_repository.dart';

class ContributionState {
  const ContributionState({
    this.contributions = const [],
    this.placeEdits = const [],
    this.isLoading = false,
    this.error,
  });

  final List<Contribution> contributions;
  final List<PlaceEditSuggestion> placeEdits;
  final bool isLoading;
  final String? error;

  ContributionState copyWith({
    List<Contribution>? contributions,
    List<PlaceEditSuggestion>? placeEdits,
    bool? isLoading,
    String? error,
  }) => ContributionState(
    contributions: contributions ?? this.contributions,
    placeEdits: placeEdits ?? this.placeEdits,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class ContributionNotifier extends Notifier<ContributionState> {
  @override
  ContributionState build() {
    Future.microtask(loadMine);
    return const ContributionState(isLoading: true);
  }

  Future<void> loadMine() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(contributionRepositoryProvider);
    try {
      final contributions = await repo.myContributions();
      final edits = await repo.myPlaceEdits();
      state = state.copyWith(
        contributions: contributions,
        placeEdits: edits,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được đóng góp của bạn: $e',
      );
    }
  }

  /// Gửi đóng góp mới. Trả về thông báo lỗi (null khi thành công).
  /// Trả về `'duplicate:<placeId>'` khi link đã được đóng góp trước đó.
  Future<String?> submitContribution(String mapsUrl) async {
    final repo = ref.read(contributionRepositoryProvider);
    try {
      final check = await repo.checkMapsUrl(mapsUrl);
      if (check.exists) return 'duplicate:${check.placeId ?? ''}';
      await repo.createContribution(mapsUrl);
      await loadMine();
      return null;
    } catch (e) {
      return 'Gửi đóng góp thất bại: $e';
    }
  }

  /// Gửi đề xuất sửa. Trả về thông báo lỗi (null khi thành công).
  Future<String?> submitPlaceEdit({
    required String placeId,
    required String field,
    required String suggestedValue,
  }) async {
    final repo = ref.read(contributionRepositoryProvider);
    try {
      await repo.createPlaceEdit(
        placeId: placeId,
        field: field,
        suggestedValue: suggestedValue,
      );
      await loadMine();
      return null;
    } catch (e) {
      return 'Gửi đề xuất thất bại: $e';
    }
  }
}

final contributionProvider =
    NotifierProvider<ContributionNotifier, ContributionState>(
      ContributionNotifier.new,
    );
