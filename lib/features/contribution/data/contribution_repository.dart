import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import 'contribution_models.dart';

abstract interface class ContributionRepository {
  /// Kiểm tra link Google Maps đã được đóng góp chưa.
  Future<({bool exists, String? placeId})> checkMapsUrl(String mapsUrl);

  /// Gửi đóng góp địa điểm mới bằng link Google Maps.
  Future<Contribution> createContribution(String mapsUrl);

  /// Đóng góp của tôi (chờ duyệt / đã duyệt / từ chối).
  Future<List<Contribution>> myContributions();

  /// Địa điểm tôi đã đóng góp (đã gắn place_id).
  Future<List<Contribution>> myContributedPlaces();

  /// Gửi đề xuất sửa thông tin 1 địa điểm.
  Future<PlaceEditSuggestion> createPlaceEdit({
    required String placeId,
    required String field,
    required String suggestedValue,
  });

  /// Đề xuất sửa của tôi.
  Future<List<PlaceEditSuggestion>> myPlaceEdits();
}

List<Contribution> _parseContributions(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(Contribution.fromJson)
      .toList();
}

List<PlaceEditSuggestion> _parsePlaceEdits(dynamic data) {
  final list = data is List ? data : const [];
  return list
      .whereType<Map<String, dynamic>>()
      .map(PlaceEditSuggestion.fromJson)
      .toList();
}

class MockContributionRepository implements ContributionRepository {
  final List<Contribution> _mine = [];
  final List<PlaceEditSuggestion> _edits = [];

  @override
  Future<({bool exists, String? placeId})> checkMapsUrl(
    String mapsUrl,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final hit = _mine.where((c) => c.mapsUrl == mapsUrl).firstOrNull;
    return (exists: hit != null, placeId: hit?.placeId);
  }

  @override
  Future<Contribution> createContribution(String mapsUrl) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = Contribution(
      id: 'c_mock_${DateTime.now().millisecondsSinceEpoch}',
      mapsUrl: mapsUrl,
      status: 'pending',
      createdAt: DateTime.now().toIso8601String(),
    );
    _mine.insert(0, item);
    return item;
  }

  @override
  Future<List<Contribution>> myContributions() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_mine);
  }

  @override
  Future<List<Contribution>> myContributedPlaces() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _mine.where((c) => c.placeId != null).toList();
  }

  @override
  Future<PlaceEditSuggestion> createPlaceEdit({
    required String placeId,
    required String field,
    required String suggestedValue,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final item = PlaceEditSuggestion(
      id: 'pe_mock_${DateTime.now().millisecondsSinceEpoch}',
      placeId: placeId,
      field: field,
      suggestedValue: suggestedValue,
      status: 'pending',
      createdAt: DateTime.now().toIso8601String(),
    );
    _edits.insert(0, item);
    return item;
  }

  @override
  Future<List<PlaceEditSuggestion>> myPlaceEdits() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return List.of(_edits);
  }
}

class RemoteContributionRepository implements ContributionRepository {
  RemoteContributionRepository(this._dioClient);

  final DioClient _dioClient;

  @override
  Future<({bool exists, String? placeId})> checkMapsUrl(
    String mapsUrl,
  ) async {
    final res = await _dioClient.dio.get<Map<String, dynamic>>(
      ApiConfig.contributionsCheck,
      queryParameters: {'mapsUrl': mapsUrl},
    );
    final data = res.data ?? const {};
    return (
      exists: data['exists'] as bool? ?? false,
      placeId: data['placeId'] as String?,
    );
  }

  @override
  Future<Contribution> createContribution(String mapsUrl) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      ApiConfig.contributions,
      data: {'mapsUrl': mapsUrl},
    );
    return Contribution.fromJson(res.data ?? const {});
  }

  @override
  Future<List<Contribution>> myContributions() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.contributionsMe,
      queryParameters: const {'limit': 50},
    );
    return _parseContributions(res.data);
  }

  @override
  Future<List<Contribution>> myContributedPlaces() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.contributionsMePlaces,
      queryParameters: const {'limit': 50},
    );
    return _parseContributions(res.data);
  }

  @override
  Future<PlaceEditSuggestion> createPlaceEdit({
    required String placeId,
    required String field,
    required String suggestedValue,
  }) async {
    final res = await _dioClient.dio.post<Map<String, dynamic>>(
      '${ApiConfig.placeEditSuggestions}/',
      data: {
        'placeId': placeId,
        'field': field,
        'suggestedValue': suggestedValue,
      },
    );
    return PlaceEditSuggestion.fromJson(res.data ?? const {});
  }

  @override
  Future<List<PlaceEditSuggestion>> myPlaceEdits() async {
    final res = await _dioClient.dio.get<List<dynamic>>(
      ApiConfig.placeEditSuggestionsMe,
      queryParameters: const {'limit': 50},
    );
    return _parsePlaceEdits(res.data);
  }
}

final contributionRepositoryProvider = Provider<ContributionRepository>((
  ref,
) {
  if (EnvConfig.useMock) return MockContributionRepository();
  return RemoteContributionRepository(ref.watch(dioClientProvider));
});
