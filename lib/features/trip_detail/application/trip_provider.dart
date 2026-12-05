import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/trip_models.dart';
import '../data/trip_repository.dart';

class TripNotifier extends Notifier<List<Trip>> {
  @override
  List<Trip> build() {
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    try {
      state = await ref.read(tripRepositoryProvider).getTrips();
    } catch (_) {}
  }

  Future<Trip> createTrip({
    required String title,
    required List<String> destinations,
    required int dayCount,
    required int budgetLimitVnd,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final trip = await ref
        .read(tripRepositoryProvider)
        .createTrip(
          title: title,
          destinations: destinations,
          dayCount: dayCount,
          budgetLimitVnd: budgetLimitVnd,
          startDate: startDate,
          endDate: endDate,
        );
    state = [trip, ...state];
    return trip;
  }

  Future<bool> joinByCode(String code, String userName) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return false;
    final idx = state.indexWhere((t) => t.inviteCode == normalized);
    try {
      final joined = await ref
          .read(tripRepositoryProvider)
          .joinByCode(normalized, userName);
      if (joined == null) return false;
      if (idx != -1) {
        state = [
          for (var i = 0; i < state.length; i++) i == idx ? joined : state[i],
        ];
      } else {
        state = [joined, ...state];
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> addActivity(String tripId, TripActivity activity) async {
    final saved = await ref
        .read(tripRepositoryProvider)
        .addActivity(tripId, activity);
    state = state.map((t) {
      if (t.id != tripId) return t;
      return t.copyWith(activities: [...t.activities, saved]);
    }).toList();
  }

  Future<void> addExpense(String tripId, TripExpense expense) async {
    final saved = await ref
        .read(tripRepositoryProvider)
        .addExpense(tripId, expense);
    state = state.map((t) {
      if (t.id != tripId) return t;
      return t.copyWith(expenses: [saved, ...t.expenses]);
    }).toList();
    ref.invalidate(walletProvider);
  }

  Future<void> toggleNote(String tripId, String noteId) async {
    final trip = state.cast<Trip?>().firstWhere(
      (t) => t?.id == tripId,
      orElse: () => null,
    );
    final note = trip?.notes.cast<TripNote?>().firstWhere(
      (n) => n?.id == noteId,
      orElse: () => null,
    );
    if (note == null) return;
    final done = await ref
        .read(tripRepositoryProvider)
        .toggleNote(tripId, noteId, note.done);
    state = state.map((t) {
      if (t.id != tripId) return t;
      return t.copyWith(
        notes: t.notes
            .map((n) => n.id == noteId ? n.copyWith(done: done) : n)
            .toList(),
      );
    }).toList();
  }

  Future<void> addNote(String tripId, String text, {bool isTodo = false}) async {
    if (text.trim().isEmpty) return;
    final saved = await ref
        .read(tripRepositoryProvider)
        .addNote(tripId, text, isTodo: isTodo);
    state = state.map((t) {
      if (t.id != tripId) return t;
      return t.copyWith(notes: [...t.notes, saved]);
    }).toList();
  }

  // --- P1-6: quản lý thành viên trip ---

  /// Mời 1 người (theo userId) vào trip. Trả về true nếu gửi thành công.
  Future<bool> inviteMember(String tripId, String userId) async {
    try {
      await ref.read(tripRepositoryProvider).inviteMember(tripId, userId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<TripInvitation>> pendingInvitations() async {
    try {
      return await ref.read(tripRepositoryProvider).listPendingInvitations();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> respondInvitation(String invitationId, bool accept) async {
    try {
      await ref
          .read(tripRepositoryProvider)
          .respondInvitation(invitationId, accept);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<TripAccessRequest>> pendingAccessRequests() async {
    try {
      return await ref
          .read(tripRepositoryProvider)
          .listPendingAccessRequests();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> respondAccessRequest(String requestId, bool approve) async {
    try {
      await ref
          .read(tripRepositoryProvider)
          .respondAccessRequest(requestId, approve);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Xin vào trip (dùng cho trip chưa phải thành viên).
  Future<bool> requestAccess(String tripId, String message) async {
    try {
      await ref.read(tripRepositoryProvider).requestAccess(tripId, message);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Xóa trip (chỉ owner — server trả 403 nếu không phải owner).
  /// Trả về true nếu xóa thành công, đồng thời gỡ khỏi danh sách local.
  Future<bool> deleteTrip(String tripId) async {
    try {
      await ref.read(tripRepositoryProvider).deleteTrip(tripId);
      state = state.where((t) => t.id != tripId).toList();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final tripListProvider = NotifierProvider<TripNotifier, List<Trip>>(
  TripNotifier.new,
);

final walletProvider = FutureProvider<WalletSummary>((ref) {
  return ref.read(tripRepositoryProvider).getWallet();
});
