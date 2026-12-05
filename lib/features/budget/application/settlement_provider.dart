import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settlement_models.dart';
import '../data/settlement_repository.dart';

class SettlementState {
  const SettlementState({
    this.debts = const [],
    this.records = const [],
    this.reminders = const [],
    this.budget,
    this.userNames = const {},
    this.isLoading = false,
    this.error,
  });

  final List<SettlementDebt> debts;
  final List<SettlementRecord> records;
  final List<SettlementRecord> reminders;
  final BudgetOverview? budget;
  final Map<String, String> userNames;
  final bool isLoading;
  final String? error;

  SettlementState copyWith({
    List<SettlementDebt>? debts,
    List<SettlementRecord>? records,
    List<SettlementRecord>? reminders,
    BudgetOverview? budget,
    Map<String, String>? userNames,
    bool? isLoading,
    String? error,
  }) => SettlementState(
    debts: debts ?? this.debts,
    records: records ?? this.records,
    reminders: reminders ?? this.reminders,
    budget: budget ?? this.budget,
    userNames: userNames ?? this.userNames,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );

  String displayName(String id) => userNames[id] ?? id;
}

class SettlementNotifier extends Notifier<SettlementState> {
  String _tripId = '';

  @override
  SettlementState build() => const SettlementState(isLoading: true);

  Future<void> load(String tripId) async {
    _tripId = tripId;
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(settlementRepositoryProvider);
    try {
      final names = await repo.loadUserNames();
      final debts = await repo.getSettlements(tripId);
      final budget = await repo.getBudget(tripId);
      final reminders = await repo.getWalletReminders();
      state = state.copyWith(
        debts: debts,
        budget: budget,
        reminders: reminders,
        userNames: names,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được quyết toán: $e',
      );
    }
  }

  /// Tính lại + lưu quyết toán (POST /settlements {tripId}).
  Future<bool> confirmSettlements() async {
    final repo = ref.read(settlementRepositoryProvider);
    try {
      final records = await repo.confirmSettlements(_tripId);
      state = state.copyWith(records: records);
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Lưu quyết toán thất bại: $e');
      return false;
    }
  }

  /// Xác nhận đã trả 1 khoản.
  Future<bool> confirmPaid(String settlementId) async {
    final repo = ref.read(settlementRepositoryProvider);
    try {
      await repo.confirmPaid(settlementId);
      state = state.copyWith(
        reminders: state.reminders
            .where((r) => r.id != settlementId)
            .toList(),
        records: state.records
            .map(
              (r) => r.id == settlementId
                  ? SettlementRecord(
                      id: r.id,
                      tripId: r.tripId,
                      fromUserId: r.fromUserId,
                      toUserId: r.toUserId,
                      amountVnd: r.amountVnd,
                      status: 'paid',
                    )
                  : r,
            )
            .toList(),
      );
      return true;
    } catch (e) {
      state = state.copyWith(error: 'Xác nhận thất bại: $e');
      return false;
    }
  }
}

final settlementProvider =
    NotifierProvider<SettlementNotifier, SettlementState>(
      SettlementNotifier.new,
    );

/// Nhắc nợ toàn app (GET /wallet/reminders) — dùng cho màn Ví, không
/// gắn với 1 trip cụ thể.
final walletRemindersProvider =
    FutureProvider<List<SettlementRecord>>((ref) async {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.getWalletReminders();
    });
