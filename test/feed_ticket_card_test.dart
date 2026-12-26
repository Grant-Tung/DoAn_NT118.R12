import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelplanner/core/theme/app_theme.dart';
import 'package:travelplanner/features/feed/data/feed_models.dart';
import 'package:travelplanner/features/feed/presentation/post_card.dart';
import 'package:travelplanner/features/trip_detail/data/trip_repository.dart';
import 'package:travelplanner/shared/widgets/app_image.dart';
import 'package:travelplanner/shared/widgets/app_images.dart';

/// Ticket card lịch trình chia sẻ trên Feed/Profile:
/// hero lớn bằng ảnh cover thật của trip + đủ 4 stat + CTA
/// "Xem lịch trình"; bài trip-share không có ảnh thì không còn hộp
/// gradient xanh to trống (cover đã là hero trong ticket card).

FeedPost _tripPost({
  List<String> images = const [AppImages.hueTemple, AppImages.hueCitadel],
  String placeName = 'Huế',
  String title = 'Huế 3N2D 2026',
  String? tripId = 'trip_hue_2026',
  int? tripDays = 3,
  int? tripStops = 27,
  int? tripMembers = 12,
  String caption = 'chuyến đi team building vui vẻ',
}) => FeedPost(
  id: 'post_hue_test',
  authorName: 'kimdidau',
  authorHandle: '@kimdidau',
  title: title,
  placeName: placeName,
  address: placeName,
  category: 'Chuyến đi',
  createdAtLabel: 'đã chia sẻ chuyến đi • 21/06/2026',
  caption: caption,
  rating: 0,
  reviewCount: 0,
  foodScore: 0,
  priceScore: 0,
  spaceScore: 0,
  serviceScore: 0,
  likeCount: 19,
  comments: const [],
  accentColor: const Color(0xFF10A3FE),
  images: images,
  authorAvatar: AppImages.woman2,
  isTripShare: true,
  tripId: tripId,
  tripDays: tripDays,
  tripStops: tripStops,
  tripMembers: tripMembers,
);

const _plainPostNoImage = FeedPost(
  id: 'post_plain_test',
  authorName: 'Tester',
  authorHandle: '@tester',
  title: 'Quán Test',
  placeName: 'Quán Test',
  address: 'Hà Nội',
  category: 'Nhà hàng',
  createdAtLabel: 'Vừa xong',
  caption: 'Ngon',
  rating: 4.5,
  reviewCount: 10,
  foodScore: 5,
  priceScore: 5,
  spaceScore: 5,
  serviceScore: 5,
  likeCount: 3,
  comments: [],
  accentColor: Color(0xFF10A3FE),
  images: [],
);

Future<void> _pumpPost(
  WidgetTester tester,
  FeedPost post, {
  VoidCallback? onTripTap,
}) async {
  // Thẻ chuyến đọc tổng chi qua publicTripProvider nên cần ProviderScope
  // với repository mock; SharedPreferences rỗng cho kho dữ liệu local.
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tripRepositoryProvider.overrideWithValue(MockTripRepository()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PostCard(post: post, onTripTap: onTripTap),
          ),
        ),
      ),
    ),
  );
  // Chờ FutureProvider lấy chuyến xong rồi mới assert stat TỔNG CHI.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

/// Container có chiều cao cố định [height] (hộp placeholder cũ cao 200).
Finder _containerOfHeight(double height) => find.byWidgetPredicate(
  (w) => w is Container && w.constraints?.maxHeight == height,
);

void main() {
  testWidgets('ticket card Huế: hero lớn + đủ 4 stat + CTA Xem lịch trình', (
    tester,
  ) async {
    await _pumpPost(tester, _tripPost());

    // Hero lớn = ảnh cover thật của trip (ảnh đầu của bài), cao 190.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is AppImage &&
            w.path == AppImages.hueTemple &&
            w.height == 190,
      ),
      findsOneWidget,
    );
    expect(find.text('Huế 3N2D 2026'), findsOneWidget);
    expect(find.text('Huế'), findsOneWidget);
    expect(find.text('NGÀY'), findsOneWidget);
    expect(find.text('ĐIỂM DỪNG'), findsOneWidget);
    expect(find.text('NGƯỜI ĐI'), findsOneWidget);
    expect(find.text('TỔNG CHI'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('27'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('9,87 triệu'), findsOneWidget);
    expect(find.text('Xem lịch trình'), findsOneWidget);
    // Không còn thumb nhỏ 84×84 cũ bên phải.
    expect(
      find.byWidgetPredicate(
        (w) => w is AppImage && w.width == 84 && w.height == 84,
      ),
      findsNothing,
    );
  });

  testWidgets('bấm CTA Xem lịch trình → mở chi tiết trip', (tester) async {
    var tapped = false;
    await _pumpPost(tester, _tripPost(), onTripTap: () => tapped = true);

    await tester.tap(find.text('Xem lịch trình'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('bấm vào tiêu đề ticket card → mở chi tiết trip như cũ', (
    tester,
  ) async {
    var tapped = false;
    await _pumpPost(tester, _tripPost(), onTripTap: () => tapped = true);

    await tester.tap(find.text('Huế 3N2D 2026'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets(
    'trip-share không có ảnh: không còn hộp gradient xanh to, hero dùng ảnh Thiên Mụ',
    (tester) async {
      await _pumpPost(tester, _tripPost(images: const []));

      // Không còn hộp placeholder cao 200px + icon route to 42px cũ.
      expect(_containerOfHeight(200), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is Icon && w.size == 42),
        findsNothing,
      );
      // Hero fallback = ảnh Thiên Mụ thật, ticket card vẫn đầy đủ.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AppImage &&
              w.path == AppImages.hueTemple &&
              w.height == 190,
        ),
        findsOneWidget,
      );
      expect(find.text('Xem lịch trình'), findsOneWidget);
      expect(find.text('9,87 triệu'), findsOneWidget);
      // Không hiện dải "Chưa có ảnh" (dải đó chỉ dành cho bài thường).
      expect(find.text('Chưa có ảnh'), findsNothing);
    },
  );

  testWidgets(
    'trip-share chỉ có đúng 1 ảnh (là cover): không hiện hộp xanh trống',
    (tester) async {
      await _pumpPost(
        tester,
        _tripPost(images: const [AppImages.hueTemple]),
      );

      expect(_containerOfHeight(200), findsNothing);
      expect(find.text('Xem lịch trình'), findsOneWidget);
    },
  );

  testWidgets(
    'Quảng Trị hiện tổng chi của chính nó, không phải của Huế',
    (tester) async {
      await _pumpPost(
        tester,
        _tripPost(
          images: const [AppImages.daNangBeach],
          placeName: 'Quảng Trị',
          title: 'Quảng Trị',
          tripId: 'trip_quangtri_2026',
          tripDays: 4,
          tripStops: 29,
          tripMembers: 1,
          caption: '',
        ),
      );

      expect(find.text('TỔNG CHI'), findsOneWidget);
      expect(find.text('9,87 triệu'), findsNothing);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('29'), findsOneWidget);
      expect(find.text('Xem lịch trình'), findsOneWidget);
    },
  );

  testWidgets(
    'bài thường không có ảnh: dải nhỏ gọn 56px có chủ đích, không hộp to',
    (tester) async {
      await _pumpPost(tester, _plainPostNoImage);

      expect(_containerOfHeight(200), findsNothing);
      expect(_containerOfHeight(56), findsOneWidget);
      expect(find.text('Chưa có ảnh'), findsOneWidget);
      expect(find.text('Quán Test'), findsWidgets);
    },
  );
}
