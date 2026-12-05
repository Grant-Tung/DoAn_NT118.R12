import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'tracker_models.dart';

abstract interface class TrackerRepository {
  Future<List<TrackDayRecord>> getMyTracks();
  Future<TrackDayRecord> uploadTrack(TrackDayRecord track);
}

class MockTrackerRepository implements TrackerRepository {
  final List<TrackDayRecord> _tracks = [
    const TrackDayRecord(
      id: 'track_mock_1',
      day: '2026-12-04',
      distanceM: 8400,
      visits: [
        TrackVisit(name: 'Hồ Tây', lat: 21.0543, lng: 105.8248),
      ],
    ),
  ];

  @override
  Future<List<TrackDayRecord>> getMyTracks() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List.of(_tracks);
  }

  @override
  Future<TrackDayRecord> uploadTrack(TrackDayRecord track) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final saved = TrackDayRecord(
      id: 'track_${DateTime.now().millisecondsSinceEpoch}',
      day: track.day,
      distanceM: track.distanceM,
      segments: track.segments,
      visits: track.visits,
    );
    _tracks.insert(0, saved);
    return saved;
  }
}

class RemoteTrackerRepository implements TrackerRepository {
  RemoteTrackerRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<List<TrackDayRecord>> getMyTracks() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.meTracks,
      queryParameters: {'limit': 50},
    );
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TrackDayRecord.fromJson)
        .toList();
  }

  @override
  Future<TrackDayRecord> uploadTrack(TrackDayRecord track) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.meTracks,
      data: track.toJson(),
    );
    return TrackDayRecord.fromJson(res.data ?? const {});
  }
}

final trackerRepositoryProvider = Provider<TrackerRepository>((ref) {
  if (EnvConfig.useMock) return MockTrackerRepository();
  return RemoteTrackerRepository(ref.watch(dioClientProvider));
});
