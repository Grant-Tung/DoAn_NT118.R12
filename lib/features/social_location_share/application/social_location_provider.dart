import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../data/social_location_models.dart';
import '../data/social_location_repository.dart';

class SocialLocationState {
  const SocialLocationState({
    this.audience = LocationAudience.friends,
    this.zones = const [],
    this.jobs = const [],
    this.myLat,
    this.myLng,
    this.locationError,
    this.isLocating = false,
    this.isLoading = false,
    this.error,
  });

  final LocationAudience audience;
  final List<PrivacyZone> zones;
  final List<SocialLocationJob> jobs;
  final double? myLat;
  final double? myLng;
  final String? locationError;
  final bool isLocating;
  final bool isLoading;
  final String? error;

  SocialLocationState copyWith({
    LocationAudience? audience,
    List<PrivacyZone>? zones,
    List<SocialLocationJob>? jobs,
    double? myLat,
    double? myLng,
    String? locationError,
    bool? isLocating,
    bool? isLoading,
    String? error,
  }) => SocialLocationState(
    audience: audience ?? this.audience,
    zones: zones ?? this.zones,
    jobs: jobs ?? this.jobs,
    myLat: myLat ?? this.myLat,
    myLng: myLng ?? this.myLng,
    locationError: locationError,
    isLocating: isLocating ?? this.isLocating,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class SocialLocationNotifier extends Notifier<SocialLocationState> {
  @override
  SocialLocationState build() {
    Future.microtask(load);
    return const SocialLocationState(isLoading: true);
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    final repo = ref.read(socialLocationRepositoryProvider);
    try {
      final audience = await repo.loadAudience();
      final zones = await repo.listPrivacyZones();
      final jobs = await repo.myJobs();
      state = state.copyWith(
        audience: audience,
        zones: zones,
        jobs: jobs,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được dữ liệu chia sẻ vị trí: $e',
      );
    }
  }

  Future<void> setAudience(LocationAudience audience) async {
    state = state.copyWith(audience: audience);
    try {
      await ref.read(socialLocationRepositoryProvider).saveAudience(audience);
    } catch (_) {
      // Lưu local thất bại thì giữ lựa chọn trong phiên.
    }
  }

  /// Lấy vị trí hiện tại bằng GPS thật (mẫu theo Tracker P1-A).
  Future<void> locateMe() async {
    state = state.copyWith(isLocating: true, locationError: null);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        state = state.copyWith(
          isLocating: false,
          locationError: 'Dịch vụ vị trí đang tắt — bật GPS để chia sẻ vị trí.',
        );
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        state = state.copyWith(
          isLocating: false,
          locationError:
              'Chưa cấp quyền vị trí — bật quyền trong Cài đặt để chia sẻ vị trí.',
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 8),
        ),
      );
      state = state.copyWith(
        myLat: pos.latitude,
        myLng: pos.longitude,
        isLocating: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLocating: false,
        locationError: 'Không đọc được GPS: $e',
      );
    }
  }

  /// Thêm vùng riêng tư tại vị trí hiện tại.
  Future<String?> addPrivacyZoneHere(String name, int radiusM) async {
    if (state.myLat == null || state.myLng == null) {
      return 'Chưa có vị trí hiện tại — bấm “Lấy vị trí của tôi” trước.';
    }
    final repo = ref.read(socialLocationRepositoryProvider);
    try {
      final zone = await repo.createPrivacyZone(
        name: name,
        lat: state.myLat!,
        lng: state.myLng!,
        radiusM: radiusM,
      );
      state = state.copyWith(zones: [zone, ...state.zones]);
      return null;
    } catch (e) {
      return 'Thêm vùng riêng tư thất bại: $e';
    }
  }

  /// Gửi link mạng xã hội để nhận diện địa điểm.
  /// Trả về job (kèm candidates) hoặc thông báo lỗi.
  Future<({SocialLocationJob? job, String? error})> submitLink(
    String url,
  ) async {
    final repo = ref.read(socialLocationRepositoryProvider);
    try {
      final job = await repo.createJob(url);
      state = state.copyWith(jobs: [job, ...state.jobs]);
      return (job: job, error: null);
    } catch (e) {
      return (job: null, error: 'Xử lý link thất bại: $e');
    }
  }
}

final socialLocationProvider =
    NotifierProvider<SocialLocationNotifier, SocialLocationState>(
      SocialLocationNotifier.new,
    );
