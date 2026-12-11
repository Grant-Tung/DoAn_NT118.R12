import 'package:flutter_test/flutter_test.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/trip_detail/data/trip_models.dart';

void main() {
  group('formatVndExact — giá item marketplace, không làm tròn', () {
    test('119802 -> 119.802đ (bug báo cáo test 2: bị tròn thành 120 N đ)', () {
      expect(formatVndExact(119802), '119.802đ');
    });

    test('0 -> 0đ', () {
      expect(formatVndExact(0), '0đ');
    });

    test('1000 -> 1.000đ', () {
      expect(formatVndExact(1000), '1.000đ');
    });

    test('500 -> 500đ (dưới 1000, không có dấu chấm)', () {
      expect(formatVndExact(500), '500đ');
    });

    test('1000000 -> 1.000.000đ', () {
      expect(formatVndExact(1000000), '1.000.000đ');
    });

    test('formatVndShort không đổi (vẫn dùng cho tổng tiền)', () {
      expect(formatVndShort(119802), '120 N đ');
    });
  });

  group('FeedPost.fromJson — trip.memberCount -> tripMembers', () {
    Map<String, dynamic> tripPost(Map<String, dynamic> trip) => {
          'id': 'post-1',
          'text': 'Huế 3N2D — chia sẻ chuyến đi',
          'trip': trip,
        };

    test('trip.memberCount (camelCase, backend trả) -> tripMembers', () {
      final post = FeedPost.fromJson(tripPost({
        'id': 'trip-hue',
        'title': 'Huế 3N2D',
        'memberCount': 12,
      }));
      expect(post.isTripShare, isTrue);
      expect(post.tripMembers, 12);
    });

    test('trip.members (dạng cũ) -> tripMembers', () {
      final post = FeedPost.fromJson(tripPost({
        'id': 'trip-hue',
        'title': 'Huế 3N2D',
        'members': 5,
      }));
      expect(post.tripMembers, 5);
    });

    test('trip không có memberCount -> tripMembers null', () {
      final post = FeedPost.fromJson(tripPost({
        'id': 'trip-hue',
        'title': 'Huế 3N2D',
      }));
      expect(post.tripMembers, isNull);
    });

    test('trip.member_count (snake_case) cũng được đọc', () {
      // Bổ sung sau báo cáo agent: thêm fallback member_count ở
      // feed_models.dart để parse chịu cả snake_case.
      final post = FeedPost.fromJson(tripPost({
        'id': 'trip-hue',
        'title': 'Huế 3N2D',
        'member_count': 12,
      }));
      expect(post.tripMembers, 12);
    });
  });
}
