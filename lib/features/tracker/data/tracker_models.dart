import 'dart:math' as math;

/// Model track GPS — khớp schema backend-full (schemas_money.py:
/// TrackDayOut / TrackDayCreate). `segments[]` mỗi segment có `distanceM`
/// hoặc `points` [[lat, lng], ...]; server tự tính distance_m nếu thiếu.
/// Mọi shape backend đều là SUY LUẬN nên fromJson chịu được field thiếu/null.
class TrackPoint {
  const TrackPoint({
    required this.lat,
    required this.lng,
    this.timestamp,
  });

  factory TrackPoint.fromJson(dynamic json) {
    if (json is List && json.length >= 2) {
      return TrackPoint(
        lat: (json[0] as num?)?.toDouble() ?? 0,
        lng: (json[1] as num?)?.toDouble() ?? 0,
      );
    }
    if (json is Map<String, dynamic>) {
      return TrackPoint(
        lat: (json['lat'] as num?)?.toDouble() ?? 0,
        lng: (json['lng'] as num?)?.toDouble() ?? 0,
        timestamp: json['timestamp'] as String?,
      );
    }
    return const TrackPoint(lat: 0, lng: 0);
  }

  List<double> toJson() => [lat, lng];

  final double lat;
  final double lng;
  final String? timestamp;
}

class TrackSegment {
  const TrackSegment({this.points = const [], this.distanceM});

  factory TrackSegment.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['points'];
    final points = <TrackPoint>[];
    if (rawPoints is List) {
      for (final p in rawPoints) {
        points.add(TrackPoint.fromJson(p));
      }
    }
    return TrackSegment(
      points: points,
      distanceM: (json['distanceM'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
    'distanceM': distanceM ?? distanceMeters,
    'points': points.map((p) => p.toJson()).toList(),
  };

  final List<TrackPoint> points;
  final int? distanceM;

  /// Quãng đường đoạn (m) — dùng distanceM server trả nếu có, không thì
  /// tính haversine qua các điểm.
  int get distanceMeters {
    if (distanceM != null) return distanceM!;
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += haversineMeters(
        points[i - 1].lat,
        points[i - 1].lng,
        points[i].lat,
        points[i].lng,
      );
    }
    return total.round();
  }
}

class TrackVisit {
  const TrackVisit({required this.name, required this.lat, required this.lng});

  factory TrackVisit.fromJson(Map<String, dynamic> json) => TrackVisit(
    name: (json['name'] as String?) ?? '',
    lat: (json['lat'] as num?)?.toDouble() ?? 0,
    lng: (json['lng'] as num?)?.toDouble() ?? 0,
  );

  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lng': lng};

  final String name;
  final double lat;
  final double lng;
}

class TrackDayRecord {
  const TrackDayRecord({
    required this.id,
    required this.day,
    this.distanceM = 0,
    this.segments = const [],
    this.visits = const [],
  });

  factory TrackDayRecord.fromJson(Map<String, dynamic> json) {
    final rawSegments = json['segments'];
    final segments = <TrackSegment>[];
    if (rawSegments is List) {
      for (final s in rawSegments) {
        if (s is Map<String, dynamic>) {
          segments.add(TrackSegment.fromJson(s));
        } else if (s is Map) {
          segments.add(
            TrackSegment.fromJson(Map<String, dynamic>.from(s)),
          );
        }
      }
    }
    final rawVisits = json['visits'];
    final visits = <TrackVisit>[];
    if (rawVisits is List) {
      for (final v in rawVisits) {
        if (v is Map<String, dynamic>) {
          visits.add(TrackVisit.fromJson(v));
        } else if (v is Map) {
          visits.add(TrackVisit.fromJson(Map<String, dynamic>.from(v)));
        }
      }
    }
    return TrackDayRecord(
      id: (json['id'] as Object?)?.toString() ?? '',
      day: (json['day'] as String?) ?? '',
      distanceM: (json['distanceM'] as num?)?.toInt() ?? 0,
      segments: segments,
      visits: visits,
    );
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'distanceM': distanceM,
    'segments': segments.map((s) => s.toJson()).toList(),
    'visits': visits.map((v) => v.toJson()).toList(),
  };

  final String id;
  final String day; // YYYY-MM-DD
  final int distanceM;
  final List<TrackSegment> segments;
  final List<TrackVisit> visits;

  String get distanceLabel => distanceM >= 1000
      ? '${(distanceM / 1000).toStringAsFixed(2)} km'
      : '$distanceM m';
}

/// Khoảng cách haversine (m) giữa 2 tọa độ — dùng chung cho Tracker
/// và gợi ý nóng/lạnh của Quest.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371000.0;
  final dLat = _toRad(lat2 - lat1);
  final dLng = _toRad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRad(lat1)) *
          math.cos(_toRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadius * c;
}

double _toRad(double deg) => deg * math.pi / 180;

/// Nhãn khoảng cách nóng/lạnh cho Quest: <50m quét được, <200m gần,
/// <1km còn xa, xa hơn là rất xa.
String hotColdLabel(double distanceM) {
  if (distanceM < 50) return 'Rất gần — quét QR được rồi!';
  if (distanceM < 200) return 'Gần rồi — còn ${distanceM.round()} m';
  if (distanceM < 1000) return 'Còn xa — khoảng ${distanceM.round()} m';
  return 'Rất xa — khoảng ${(distanceM / 1000).toStringAsFixed(1)} km';
}
