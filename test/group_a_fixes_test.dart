import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:travelplanner/core/deeplink/deep_link_parser.dart';
import 'package:travelplanner/core/router/app_router.dart';
import 'package:travelplanner/core/storage/prefs_service.dart';
import 'package:travelplanner/features/budget/data/settlement_models.dart';
import 'package:travelplanner/features/budget/presentation/wallet_screen.dart';
import 'package:travelplanner/features/chat/data/chat_repository.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/data/feed_repository.dart';
import 'package:travelplanner/features/marketplace/data/marketplace_models.dart';
import 'package:travelplanner/features/quest/data/quest_models.dart';
import 'package:travelplanner/features/quest/data/quest_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('§6.2-1 deep link parser — travelplanner:// → path nội bộ', () {
    test('trip|place|quest|event|user', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://trip/abc123')),
        '/trips/abc123',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://place/hoan-kiem')),
        '/place/hoan-kiem',
      );
      expect(parseDeepLinkToRoute(Uri.parse('travelplanner://quest/q1')), '/quests');
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://event/e1')),
        '/events/e1',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://user/u1')),
        '/users/u1',
      );
    });

    test('dạng số nhiều + link https travelplanner.app', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('travelplanner://trips/abc')),
        '/trips/abc',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('https://travelplanner.app/u/u1')),
        '/users/u1',
      );
      expect(
        parseDeepLinkToRoute(
          Uri.parse('https://travelplanner.app/trip/abc'),
        ),
        '/trips/abc',
      );
    });

    test('link lạ / thiếu id → null, không crash', () {
      expect(parseDeepLinkToRoute(Uri.parse('travelplanner://trip/')), isNull);
      expect(parseDeepLinkToRoute(Uri.parse('travelplanner://unknown/x')), isNull);
      expect(parseDeepLinkToRoute(Uri.parse('https://example.com/x')), isNull);
    });
  });

  group('§6.2-8 TopActiveUser.fromJson — shape lồng thật', () {
    // Sample đúng response thật GET /v1/api/users/top-active.
    const liveJson = {
      'user': {
        'id': '74d91a0f9540497abfee2ee1c73eb216',
        'email': 'tung@demo.local',
        'username': 'tung',
        'displayName': 'Công Tùng',
        'avatarUrl': null,
        'bio': 'Tài khoản demo (seed)',
      },
      'checkinCount': 1,
    };

    test('đọc tên trong user.displayName', () {
      final u = TopActiveUser.fromJson({...liveJson, 'rank': 1});
      expect(u.name, 'Công Tùng');
      expect(u.id, '74d91a0f9540497abfee2ee1c73eb216');
      expect(u.checkinCount, 1);
      expect(u.rank, 1);
    });

    test('thiếu displayName → username; không có tên → Bạn đồng hành', () {
      final u = TopActiveUser.fromJson({
        'user': {'id': 'x', 'username': 'kimdidau'},
        'checkinCount': 3,
        'rank': 2,
      });
      expect(u.name, 'kimdidau');
      expect(
        TopActiveUser.fromJson({'user': {}, 'rank': 3}).name,
        'Bạn đồng hành',
      );
    });
  });

  group('§6.2-9 MarketplaceItem.fromJson — shape thật price_minor', () {
    // Sample đúng response thật GET /v1/api/public/marketplace-activities.
    const liveJson = {
      'id': 'water-puppet',
      'partner_id': null,
      'title': 'Thang Long Water Puppet Show Ticket',
      'description': '',
      'city': 'Hà Nội',
      'place_id': null,
      'price_minor': 119802,
      'currency': 'VND',
      'rating': 4.5,
      'review_count': 3300,
      'images': '[]',
      'category': '',
      'duration_minutes': null,
    };

    test('đọc price_minor snake_case, không còn 0đ', () {
      final item = MarketplaceItem.fromJson(liveJson);
      expect(item.priceVnd, 119802);
      expect(item.title, 'Thang Long Water Puppet Show Ticket');
      expect(item.city, 'Hà Nội');
      expect(item.rating, 4.5);
      // Server trả images "[]" → chưa có ảnh, repository sẽ xoay ảnh có sẵn.
      expect(item.image, isEmpty);
    });

    test('images dạng list / chuỗi JSON đều đọc được', () {
      expect(
        MarketplaceItem.fromJson({
          'id': 'a',
          'images': ['assets/images/places/halong.jpg'],
        }).image,
        'assets/images/places/halong.jpg',
      );
      expect(
        MarketplaceItem.fromJson({
          'id': 'a',
          'images': '["assets/images/places/halong.jpg"]',
        }).image,
        'assets/images/places/halong.jpg',
      );
    });
  });

  group('xoay vòng ảnh có sẵn theo id', () {
    test('deterministic: cùng id luôn ra cùng ảnh', () {
      const id = 'a3eb8a03d1484d9497c0b19b63f69b7c';
      expect(rotatingPhotoFor(id), rotatingPhotoFor(id));
      expect(kRotatingRealPhotos, contains(rotatingPhotoFor(id)));
    });

    test('6 id bài thật trong feed không có 2 bài liên tiếp trùng ảnh', () {
      const ids = [
        'a3eb8a03d1484d9497c0b19b63f69b7c',
        '2f7772bc24cc48ea894c6a9fbc129923',
        'f16aeccf70d740b795b7f18fe5871c79',
        '2ca4e97078794f4fa2fcc755f983bdb3',
        '12dbeb52d0804658a0f97f0e37b01598',
        'dc48951b821f4617bd7866a696fbfae4',
      ];
      final photos = ids.map(rotatingPhotoFor).toList();
      // Không dùng chung 1 ảnh cho mọi bài như trước (travelPlan).
      expect(photos.toSet().length, greaterThan(1));
      for (var i = 1; i < photos.length; i++) {
        expect(photos[i], isNot(photos[i - 1]));
      }
    });
  });

  group('§6.2-7 remoteFeedItemToPost — sample feed thật', () {
    test('bài #1 Airdream: placeId null → tên từ text, không bịa rating', () {
      final post = remoteFeedItemToPost(
        {
          'kind': 'post',
          'id': 'a3eb8a03d1484d9497c0b19b63f69b7c',
          'userId': '88bb75e1114241c28a720831ca4c6483',
          'text': 'Airdream Forest Station',
          'caption': null,
          'photoUrls': [],
          'placeId': null,
          'createdAt': '2026-12-05T11:54:37',
        },
        const {},
        const {},
      );
      expect(post.placeName, 'Airdream Forest Station');
      expect(post.title, 'Airdream Forest Station');
      expect(post.rating, 0);
      expect(post.reviewCount, 0);
      expect(post.isTripShare, isFalse);
      // Ảnh xoay vòng theo id, không phải ảnh Nikon chung.
      expect(post.images, hasLength(1));
      expect(post.images.first, rotatingPhotoFor(post.id));
    });

    test('bài Huế của kimdidau khi backend trả thêm trip → Ticket card', () {
      final post = remoteFeedItemToPost(
        {
          'kind': 'post',
          'id': '2f7772bc24cc48ea894c6a9fbc129923',
          'userId': 'a2f44123353a49c988239828b8011794',
          'text': 'Huế 3N2D — 12 người, 27 điểm đến, tổng 9,87 triệu',
          'caption': null,
          'photoUrls': [],
          'placeId': null,
          'createdAt': '2026-12-05T11:54:37',
          // Field additive backend đang bổ sung (chưa có ở response cũ).
          'tripId': 'c39bca54ff974f83b6784a2396ea06b9',
          'trip': {'title': 'Huế 3N2D', 'days': 3, 'stops': 27, 'members': 12},
        },
        const {},
        const {},
      );
      expect(post.isTripShare, isTrue);
      expect(post.tripId, 'c39bca54ff974f83b6784a2396ea06b9');
      expect(post.title, 'Huế 3N2D');
      expect(post.tripDays, 3);
      expect(post.tripStops, 27);
      expect(post.tripMembers, 12);
    });

    test('trip.coverImage của backend → ảnh thumb Ticket card', () {
      final post = remoteFeedItemToPost(
        {
          'kind': 'post',
          'id': '2f7772bc24cc48ea894c6a9fbc129923',
          'userId': 'a2f44123353a49c988239828b8011794',
          'text': 'Huế 3N2D — 12 người, 27 điểm đến, tổng 9,87 triệu',
          'caption': null,
          'photoUrls': [],
          'placeId': null,
          'createdAt': '2026-12-05T11:54:37',
          'tripId': 'c39bca54ff974f83b6784a2396ea06b9',
          'trip': {
            'id': 'c39bca54ff974f83b6784a2396ea06b9',
            'title': 'Huế 3N2D',
            'coverImage': 'assets/images/places/hue_citadel.jpg',
          },
        },
        const {},
        const {},
      );
      expect(post.isTripShare, isTrue);
      expect(post.images, ['assets/images/places/hue_citadel.jpg']);
    });

    test('bài Huế khi backend chưa trả trip → giữ hành vi cũ, không crash', () {
      final post = remoteFeedItemToPost(
        {
          'kind': 'post',
          'id': '2f7772bc24cc48ea894c6a9fbc129923',
          'userId': 'a2f44123353a49c988239828b8011794',
          'text': 'Huế 3N2D — 12 người, 27 điểm đến, tổng 9,87 triệu',
          'caption': null,
          'photoUrls': [],
          'placeId': null,
          'createdAt': '2026-12-05T11:54:37',
        },
        const {},
        const {},
      );
      expect(post.isTripShare, isFalse);
      expect(post.tripId, isNull);
      expect(post.title, 'Huế 3N2D');
    });

    test('check-in có placeId → tra tên địa điểm, giữ caption', () {
      final post = remoteFeedItemToPost(
        {
          'kind': 'checkin',
          'id': 'f16aeccf70d740b795b7f18fe5871c79',
          'userId': '74d91a0f9540497abfee2ee1c73eb216',
          'text': null,
          'caption': 'Hồ Gươm mùa thu',
          'photoUrls': [],
          'placeId': 'hoan-kiem',
          'createdAt': '2026-12-05T11:54:37',
        },
        const {},
        const {'hoan-kiem': 'Hồ Hoàn Kiếm'},
      );
      expect(post.placeName, 'Hồ Hoàn Kiếm');
      expect(post.caption, 'Hồ Gươm mùa thu');
      expect(post.category, 'Tham quan');
    });

    test('FeedPost.fromJson đọc trip lồng dạng trip_id / trip{}', () {
      final post = FeedPost.fromJson({
        'id': 'p1',
        'trip_id': 't1',
        'trip': {'title': 'Huế 3N2D', 'days': 3},
      });
      expect(post.isTripShare, isTrue);
      expect(post.tripId, 't1');
      expect(post.tripDays, 3);
    });
  });

  group('§6.2-12 quest — dedupe + place_id snake_case', () {
    test('dedupeQuestsById giữ 1 bản khi trùng id', () {
      const q1 = Quest(id: 'q1', title: 'Khám phá Phố cổ Hà Nội');
      const q1dup = Quest(id: 'q1', title: 'Khám phá Phố cổ Hà Nội');
      const q2 = Quest(id: 'q2', title: 'Dấu ấn Cố Đô Huế');
      expect(dedupeQuestsById([q1, q1dup, q2]).map((q) => q.id).toList(), [
        'q1',
        'q2',
      ]);
    });

    test('QuestCheckpoint.fromJson đọc place_id của server', () {
      final cp = QuestCheckpoint.fromJson({
        'id': 'cp1',
        'place_id': 'hoan-kiem',
        'question': 'Hồ Hoàn Kiếm còn có tên gọi khác là gì?',
        'answer': 'Hồ Gươm',
      });
      expect(cp.id, 'cp1');
      expect(cp.placeId, 'hoan-kiem');
    });
  });

  group('§6.2-10b mergeSettlementItems — gộp quyết toán nhiều trip', () {
    test('khử trùng cùng khoản ở 2 trip, bỏ khoản 0đ, map tên', () {
      final merged = mergeSettlementItems(
        [
          (
            [
              const SettlementDebt(
                fromUserId: 'u_tung',
                toUserId: 'u_kim',
                amountVnd: 664348,
              ),
              const SettlementDebt(
                fromUserId: 'u_a',
                toUserId: 'u_kim',
                amountVnd: 822340,
              ),
            ],
            'Huế 3N2D',
          ),
          (
            [
              // Trùng khoản Huế (mock bỏ qua tripId) → chỉ giữ 1.
              const SettlementDebt(
                fromUserId: 'u_tung',
                toUserId: 'u_kim',
                amountVnd: 664348,
              ),
              const SettlementDebt(
                fromUserId: 'u_b',
                toUserId: 'u_kim',
                amountVnd: 0,
              ),
            ],
            'Hà Nội',
          ),
        ],
        const {'u_tung': 'Tùng', 'u_kim': 'Kim', 'u_a': 'An'},
      );
      expect(merged, hasLength(2));
      expect(merged[0].from, 'Tùng');
      expect(merged[0].to, 'Kim');
      expect(merged[0].amountVnd, 664348);
      expect(merged[0].tripTitle, 'Huế 3N2D');
      expect(merged[1].from, 'An');
    });
  });

  group('chat Grunt (dữ liệu mẫu)', () {
    test('getOrCreateGruntThread trả thread Grunt', () async {
      final thread = await MockChatRepository().getOrCreateGruntThread();
      expect(thread.isAi, isTrue);
      expect(thread.id, 'conv_grunt');
      expect(thread.title, 'Grunt');
    });
  });

  group('§6.2-1 AppErrorScreen — trang lỗi route', () {
    testWidgets('màn lỗi cuộn được, nút Về trang chủ đi tới /home', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/khong-co-route',
        errorBuilder: (context, state) =>
            AppErrorScreen(error: state.error.toString()),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) =>
                const Scaffold(body: Text('Dành cho bạn')),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy trang'), findsOneWidget);
      await tester.tap(find.text('Về trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('Dành cho bạn'), findsOneWidget);
    });

    testWidgets('router thật: deep link travelplanner://quest → /quests, '
        'location lạ → trang lỗi rồi về /home', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: Consumer(
            builder: (context, ref, _) {
              router = ref.read(appRouterProvider);
              return MaterialApp.router(routerConfig: router);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      router.go('travelplanner://quest/abc');
      await tester.pumpAndSettle();
      expect(find.text('Quest Truy Tìm'), findsOneWidget);
      expect(find.text('Không tìm thấy trang'), findsNothing);

      router.go('/khong-co-route-xyz');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy trang'), findsOneWidget);
      await tester.tap(find.text('Về trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('Dành cho bạn'), findsOneWidget);

      router.go('/');
      await tester.pumpAndSettle();
      expect(find.text('Dành cho bạn'), findsOneWidget);
    });
  });
}
