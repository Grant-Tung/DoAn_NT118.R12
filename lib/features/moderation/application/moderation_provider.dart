import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/moderation_repository.dart';
import '../data/report_models.dart';

class ModerationState {
  const ModerationState({
    this.myReports = const [],
    this.isLoading = false,
    this.error,
  });

  final List<SubmittedReport> myReports;
  final bool isLoading;
  final String? error;

  ModerationState copyWith({
    List<SubmittedReport>? myReports,
    bool? isLoading,
    String? error,
  }) => ModerationState(
    myReports: myReports ?? this.myReports,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class ModerationNotifier extends Notifier<ModerationState> {
  @override
  ModerationState build() {
    Future.microtask(loadMyReports);
    return const ModerationState(isLoading: true);
  }

  Future<void> loadMyReports() async {
    try {
      final reports = await ref
          .read(moderationRepositoryProvider)
          .listMyReports();
      state = state.copyWith(myReports: reports, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được lịch sử báo cáo: $e',
      );
    }
  }

  /// Gửi báo cáo. Trả về thông báo lỗi (null khi thành công).
  Future<String?> submitReport({
    required String targetType,
    required String targetId,
    String targetLabel = '',
    required String reason,
    String detail = '',
  }) async {
    final repo = ref.read(moderationRepositoryProvider);
    try {
      await repo.submitReport(
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        detail: detail,
      );
      await repo.saveMyReport(
        SubmittedReport(
          id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
          targetType: targetType,
          targetId: targetId,
          targetLabel: targetLabel,
          reason: reason,
          detail: detail,
          createdAt: DateTime.now(),
        ),
      );
      await loadMyReports();
      return null;
    } catch (e) {
      return 'Gửi báo cáo thất bại: $e';
    }
  }
}

final moderationProvider =
    NotifierProvider<ModerationNotifier, ModerationState>(
      ModerationNotifier.new,
    );
