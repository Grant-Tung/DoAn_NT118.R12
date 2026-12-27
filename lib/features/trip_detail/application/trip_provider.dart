import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/trip_models.dart';
import '../data/trip_repository.dart';

/// Trạng thái tải của danh sách trip: `tripListProvider` là
/// `List<Trip>` thuần nên không tự mang được loading/error — các màn dùng
/// nó (TripList, TripDetail, SharedTrip, Export, TravelBook, Profile) đã
/// hiểu "danh sách rỗng" = "không có trip" ngay cả khi đang tải hoặc tải
/// lỗi, dẫn tới empty state giả và màn "Không tìm thấy chuyến đi" giả
/// trong 1 frame đầu / khi backend lỗi. Mặc định loading = true cho tới
/// khi lần tải đầu tiên xong (thành công hay lỗi); các test stub
/// `tripListProvider` bằng notifier cố định thì override thêm 2 provider
/// này bằng `false`/`null`.
///
/// Riverpod 3 đã bỏ `StateProvider` nên dùng `NotifierProvider` với 2
/// notifier nhỏ dưới đây. `TripListLoadingNotifier` nhận giá trị khởi tạo
/// để test stub `tripListProvider` có thể override về `false` (notifier
/// cố định không gọi `load()`).
class TripListLoadingNotifier extends Notifier<bool> {
  TripListLoadingNotifier([this.initialValue = true]);

  final bool initialValue;

  @override
  bool build() => initialValue;
}

class _TripListErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;
}

final tripListLoadingProvider =
    NotifierProvider<TripListLoadingNotifier, bool>(
      TripListLoadingNotifier.new,
    );
final tripListErrorProvider =
    NotifierProvider<_TripListErrorNotifier, String?>(
      _TripListErrorNotifier.new,
    );

class TripNotifier extends Notifier<List<Trip>> {
  int _loadVersion = 0;
  @override
  List<Trip> build() {
    ref.watch(tripRepositoryProvider);
    _loadVersion++;
    Future.microtask(load);
    return const [];
  }

  Future<void> load() async {
    final requestVersion = ++_loadVersion;
    ref.read(tripListLoadingProvider.notifier).state = true;
    ref.read(tripListErrorProvider.notifier).state = null;
    try {
      final trips = await ref.read(tripRepositoryProvider).getTrips();
      if (!ref.mounted || requestVersion != _loadVersion) return;
      state = trips;
    } catch (e) {
      // Lỗi mạng/server: giữ danh sách cũ (nếu có) để màn hình không
      // trắng trơn, đồng thời báo lỗi để màn hình hiện nút thử lại.
      if (!ref.mounted || requestVersion != _loadVersion) return;

      if (e is OfflineTripDataUnavailable) {
        ref.read(tripListErrorProvider.notifier).state =
            OfflineTripDataUnavailable.message;
        return;
      }

      ref.read(tripListErrorProvider.notifier).state =
          'Không tải được chuyến đi: $e';
    } finally {
      if (ref.mounted && requestVersion == _loadVersion) {
        ref.read(tripListLoadingProvider.notifier).state = false;
      }
    }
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
    ref.invalidate(publicTripProvider(trip.id));
    return trip;
  }

  /// Lưu lộ trình gợi ý thành chuyến đi: chuyến mới đứng đầu danh
  /// sách ngay, đồng thời làm mới chi tiết công khai của nó.
  Future<Trip> createSuggestedTrip({
    required String title,
    required String city,
    required int dayCount,
    required int budgetLimitVnd,
    required List<TripActivity> activities,
  }) async {
    final trip = await ref
        .read(tripRepositoryProvider)
        .createSuggestedTrip(
          title: title,
          city: city,
          dayCount: dayCount,
          budgetLimitVnd: budgetLimitVnd,
          activities: activities,
        );
    state = [trip, ...state.where((t) => t.id != trip.id)];
    ref.invalidate(publicTripProvider(trip.id));
    return trip;
  }

  Future<bool> joinByCode(String code, String userName) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return false;

    try {
      final repo = ref.read(tripRepositoryProvider);
      final joined = await repo.joinByCode(normalized, userName);
      if (joined == null || !ref.mounted ||
          !identical(repo, ref.read(tripRepositoryProvider))) {
        return false;
      }

      state = [
        joined,
        ...state.where((t) => t.id != joined.id),
      ];

      ref.invalidate(publicTripProvider(joined.id));

      if (repo is RemoteTripRepository) {
        await repo.saveSnapshot(state);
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
    // Không invalidate publicTripProvider ở đây: thêm điểm từ màn
    // chuyến chia sẻ mà tải lại chính màn đó sẽ mất vị trí cuộn và
    // điểm vừa thêm lại hiện thêm 1 hàng. Chỉ addExpense mới cần làm
    // mới để thẻ Feed/màn chia sẻ cập nhật tổng chi động.
  }

  Future<void> addExpense(String tripId, TripExpense expense) async {
    final saved = await ref
        .read(tripRepositoryProvider)
        .addExpense(tripId, expense);
    state = state.map((t) {
      if (t.id != tripId) return t;
      return t.copyWith(expenses: [
  saved,
  ...t.expenses.where((e) => e.id != saved.id),
]);
    }).toList();
    ref.invalidate(walletProvider);
    ref.invalidate(publicTripProvider(tripId));

    final repo = ref.read(tripRepositoryProvider);
    if (repo is RemoteTripRepository) {
      await repo.saveSnapshot(state);
    }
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

  // --- quản lý thành viên trip ---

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

  /// Tạo bản sao của 1 trip công khai ("Dùng lịch trình này"). Trả về
  /// trip mới và thêm vào danh sách; throw lỗi (vd 402 chưa đủ 10 sao)
  /// để màn hình báo đúng lý do thay vì toast chung chung.
  Future<Trip> cloneTrip(String tripId, {String? title}) async {
    final trip = await ref
        .read(tripRepositoryProvider)
        .cloneTrip(tripId, title: title);
    state = [trip, ...state];
    ref.invalidate(publicTripProvider(tripId));
    return trip;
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
      ref.invalidate(publicTripProvider(tripId));
      return true;
    } catch (_) {
      return false;
    }
  }
}

final tripListProvider = NotifierProvider<TripNotifier, List<Trip>>(
  TripNotifier.new,
);

/// Chi tiết 1 trip CÔNG KHAI theo id — dùng cho màn `/shared-trip/:id`.
/// null = trip không tồn tại (404); lỗi khác (mất mạng, 403) throw để
/// màn hình hiện trạng thái lỗi + nút thử lại.
final publicTripProvider = FutureProvider.family<Trip?, String>((
  ref,
  tripId,
) async {
  return ref.read(tripRepositoryProvider).getPublicTrip(tripId);
});

final walletProvider = FutureProvider<WalletSummary>((ref) {
  return ref.read(tripRepositoryProvider).getWallet();
});
