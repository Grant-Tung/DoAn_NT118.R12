import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../data/tracker_models.dart';
import '../data/tracker_repository.dart';

enum TrackerStatus { idle, recording, stopped }

class TrackerState {
  const TrackerState({
    this.status = TrackerStatus.idle,
    this.seconds = 0,
    this.distanceM = 0,
    this.points = const [],
    this.visits = const [],
    this.savedTracks = const [],
    this.isLoading = false,
    this.error,
    this.mockMode = false,
    this.gpsMessage,
  });

  final TrackerStatus status;
  final int seconds;
  final int distanceM;
  final List<TrackPoint> points;
  final List<TrackVisit> visits;
  final List<TrackDayRecord> savedTracks;
  final bool isLoading;
  final String? error;

  /// true = đang ghi bằng timer giả vì không có GPS/quyền (ghi rõ trong UI).
  final bool mockMode;
  final String? gpsMessage;

  bool get isRecording => status == TrackerStatus.recording;

  String get distanceLabel => distanceM >= 1000
      ? '${(distanceM / 1000).toStringAsFixed(2)} km'
      : '$distanceM m';

  String get durationLabel {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return m > 0 ? '$m phút ${s}s' : '${s}s';
  }

  double get avgSpeedKmh =>
      seconds <= 0 ? 0 : (distanceM / seconds) * 3.6;

  TrackerState copyWith({
    TrackerStatus? status,
    int? seconds,
    int? distanceM,
    List<TrackPoint>? points,
    List<TrackVisit>? visits,
    List<TrackDayRecord>? savedTracks,
    bool? isLoading,
    String? error,
    bool? mockMode,
    String? gpsMessage,
  }) => TrackerState(
    status: status ?? this.status,
    seconds: seconds ?? this.seconds,
    distanceM: distanceM ?? this.distanceM,
    points: points ?? this.points,
    visits: visits ?? this.visits,
    savedTracks: savedTracks ?? this.savedTracks,
    isLoading: isLoading ?? this.isLoading,
    error: error,
    mockMode: mockMode ?? this.mockMode,
    gpsMessage: gpsMessage ?? this.gpsMessage,
  );
}

class TrackerNotifier extends Notifier<TrackerState> {
  StreamSubscription<Position>? _positionSub;
  Timer? _timer;
  Timer? _mockTimer;

  @override
  TrackerState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _mockTimer?.cancel();
      _positionSub?.cancel();
    });
    Future.microtask(loadSaved);
    return const TrackerState();
  }

  Future<void> loadSaved() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final tracks = await ref
          .read(trackerRepositoryProvider)
          .getMyTracks();
      state = state.copyWith(savedTracks: tracks, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không tải được hành trình đã ghi: $e',
      );
    }
  }

  /// Bắt đầu ghi: xin quyền GPS + bật stream vị trí. Không có GPS/quyền
  /// thì chuyển sang chế độ demo bằng timer (ghi rõ mockMode).
  Future<void> start() async {
    if (state.isRecording) return;
    var mockMode = false;
    String? gpsMessage;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        mockMode = true;
        gpsMessage = 'Dịch vụ vị trí đang tắt — đang ghi ở chế độ demo.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          mockMode = true;
          gpsMessage =
              'Chưa cấp quyền vị trí — đang ghi ở chế độ demo. '
              'Bật quyền trong Cài đặt để ghi GPS thật.';
        }
      }
    } catch (e) {
      mockMode = true;
      gpsMessage = 'Không đọc được GPS ($e) — đang ghi ở chế độ demo.';
    }

    state = state.copyWith(
      status: TrackerStatus.recording,
      seconds: 0,
      distanceM: 0,
      points: const [],
      visits: const [],
      mockMode: mockMode,
      gpsMessage: gpsMessage,
      error: null,
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(seconds: state.seconds + 1);
    });
    if (mockMode) {
      // Chế độ demo: cộng quãng đường giả như màn cũ (ghi rõ là demo).
      _mockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        state = state.copyWith(distanceM: state.distanceM + 20);
      });
      return;
    }
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 10,
      ),
    ).listen(
      (pos) {
        final point = TrackPoint(
          lat: pos.latitude,
          lng: pos.longitude,
          timestamp: pos.timestamp.toIso8601String(),
        );
        final points = [...state.points, point];
        var added = 0.0;
        if (points.length >= 2) {
          final prev = points[points.length - 2];
          added = haversineMeters(prev.lat, prev.lng, point.lat, point.lng);
        }
        // Lọc nhiễu GPS: bỏ qua bước nhảy > 500 m trong 1 lần cập nhật.
        if (added > 500) return;
        state = state.copyWith(
          points: points,
          distanceM: state.distanceM + added.round(),
        );
      },
      onError: (Object e) {
        state = state.copyWith(
          error: 'Lỗi GPS: $e',
          mockMode: true,
          gpsMessage: 'GPS lỗi giữa chừng — chuyển sang chế độ demo.',
        );
      },
    );
  }

  /// Đánh dấu điểm đã ghé tại vị trí GPS hiện tại (hoặc vị trí cuối).
  Future<void> markVisit() async {
    var lat = 0.0;
    var lng = 0.0;
    if (state.points.isNotEmpty) {
      lat = state.points.last.lat;
      lng = state.points.last.lng;
    } else {
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            timeLimit: Duration(seconds: 8),
          ),
        );
        lat = pos.latitude;
        lng = pos.longitude;
      } catch (_) {}
    }
    if (lat == 0 && lng == 0) {
      state = state.copyWith(error: 'Chưa có vị trí để đánh dấu điểm ghé.');
      return;
    }
    state = state.copyWith(
      visits: [
        ...state.visits,
        TrackVisit(
          name:
              'Điểm ghé ${state.visits.length + 1} · ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
          lat: lat,
          lng: lng,
        ),
      ],
    );
  }

  /// Dừng ghi + lưu track ngày hôm nay lên server (hoặc mock).
  Future<void> stopAndSave() async {
    if (!state.isRecording) return;
    _timer?.cancel();
    _mockTimer?.cancel();
    await _positionSub?.cancel();
    _timer = null;
    _mockTimer = null;
    _positionSub = null;
    final day = DateTime.now().toIso8601String().split('T').first;
    final track = TrackDayRecord(
      id: '',
      day: day,
      distanceM: state.distanceM,
      segments: [
        TrackSegment(points: state.points),
      ],
      visits: state.visits,
    );
    state = state.copyWith(status: TrackerStatus.stopped, isLoading: true);
    try {
      final saved = await ref
          .read(trackerRepositoryProvider)
          .uploadTrack(track);
      state = state.copyWith(
        savedTracks: [saved, ...state.savedTracks],
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Không đồng bộ được hành trình: $e',
      );
    }
  }

  /// Hủy phiên ghi hiện tại (không lưu).
  void discard() {
    _timer?.cancel();
    _mockTimer?.cancel();
    _positionSub?.cancel();
    _timer = null;
    _mockTimer = null;
    _positionSub = null;
    state = TrackerState(savedTracks: state.savedTracks);
  }

  /// Chia sẻ lộ trình: trả về bản tóm tắt để UI copy/chia sẻ.
  String shareSummary() {
    final buf = StringBuffer()
      ..writeln('Hành trình TravelPlanner — ${DateTime.now().toIso8601String().split('T').first}')
      ..writeln('Quãng đường: ${state.distanceLabel}')
      ..writeln('Thời gian: ${state.durationLabel}')
      ..writeln(
        'Tốc độ trung bình: ${state.avgSpeedKmh.toStringAsFixed(1)} km/h',
      )
      ..writeln('Điểm đã ghi: ${state.points.length}');
    for (final v in state.visits) {
      buf.writeln('• ${v.name}');
    }
    return buf.toString();
  }
}

final trackerProvider = NotifierProvider<TrackerNotifier, TrackerState>(
  TrackerNotifier.new,
);
