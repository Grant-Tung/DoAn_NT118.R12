// Chunk 7 — làm giàu mock data explore:
// - Số lượng tối thiểu places/foods theo từng thành phố (Hà Nội / Huế /
//   Đà Lạt), dữ liệu mock cũ giữ nguyên (13 places, 8 foods).
// - Tọa độ mọi place phải nằm trong bounding box đúng thành phố + rating
//   trong khoảng hợp lệ.
// - Màn Explore với list dài hơn không tràn ở 360x800 và 320x700.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goroute_fe/core/localization/app_strings.dart';
import 'package:goroute_fe/core/theme/app_theme.dart';
import 'package:goroute_fe/features/explore/data/explore_repository.dart';
import 'package:goroute_fe/features/explore/presentation/explore_screen.dart';

final _repo = MockExploreRepository();

// Bounding box từng thành phố (rộng vừa đủ ôm các điểm thật trong nội
// thành + vùng ven như Đồi chè Cầu Đất, Lăng Minh Mạng).
const _cityBox = {
  'Hà Nội': (20.9, 21.1, 105.7, 105.95),
  'Huế': (16.35, 16.55, 107.45, 107.65),
  'Đà Lạt': (11.85, 12.0, 108.40, 108.65),
};

Future<void> _loadFonts() async {
  final loader = FontLoader('BeVietnamPro')
    ..addFont(
      Future.value(
        ByteData.view(
          File(
            'assets/fonts/BeVietnamPro-Regular.ttf',
          ).readAsBytesSync().buffer,
        ),
      ),
    )
    ..addFont(
      Future.value(
        ByteData.view(
          File('assets/fonts/BeVietnamPro-Bold.ttf').readAsBytesSync().buffer,
        ),
      ),
    )
    ..addFont(
      Future.value(
        ByteData.view(
          File(
            'assets/fonts/BeVietnamPro-SemiBold.ttf',
          ).readAsBytesSync().buffer,
        ),
      ),
    );
  await loader.load();
}

void main() {
  group('Mock explore data richness (Chunk 7)', () {
    test('giữ nguyên dữ liệu mock cũ', () async {
      final places = await _repo.getPlaces();
      final foods = await _repo.getFoods();
      // 13 places + 8 foods cũ vẫn còn, không bị ghi đè/xóa.
      expect(places.length, greaterThanOrEqualTo(13));
      expect(foods.length, greaterThanOrEqualTo(8));
      for (final id in const [
        'p_hanoi_1',
        'p_hanoi_2',
        'p_hanoi_3',
        'p_hanoi_4',
        'p_dalat_1',
        'p_dalat_2',
        'p_hue_1',
        'p_hue_2',
        'p_halong_1',
        'p_hoian_1',
        'p_danang_1',
        'p_sapa_1',
        'p_ninhbinh_1',
      ]) {
        expect(places.map((p) => p.id), contains(id), reason: 'thiếu $id');
      }
      for (final id in const [
        'f_hn_1',
        'f_hn_2',
        'f_hn_3',
        'f_hue_1',
        'f_hn_4',
        'f_hn_5',
        'f_dn_1',
        'f_dl_1',
      ]) {
        expect(foods.map((f) => f.id), contains(id), reason: 'thiếu $id');
      }
      // Không trùng id.
      expect(
        places.map((p) => p.id).toSet().length,
        places.length,
        reason: 'trùng id place',
      );
      expect(
        foods.map((f) => f.id).toSet().length,
        foods.length,
        reason: 'trùng id food',
      );
    });

    test('places: Hà Nội >= 8, Huế >= 8, Đà Lạt >= 8', () async {
      for (final city in ['Hà Nội', 'Huế', 'Đà Lạt']) {
        final places = await _repo.getPlaces(city: city);
        expect(
          places.length,
          greaterThanOrEqualTo(8),
          reason: 'places $city chỉ có ${places.length}',
        );
      }
    });

    test('foods: mỗi thành phố Hà Nội / Huế / Đà Lạt >= 6', () async {
      for (final city in ['Hà Nội', 'Huế', 'Đà Lạt']) {
        final foods = await _repo.getFoods(city: city);
        expect(
          foods.length,
          greaterThanOrEqualTo(6),
          reason: 'foods $city chỉ có ${foods.length}',
        );
      }
    });

    test('mọi place: tọa độ đúng thành phố + rating hợp lệ', () async {
      final places = await _repo.getPlaces();
      for (final p in places) {
        expect(p.name, isNotEmpty);
        expect(p.address, isNotEmpty);
        expect(p.image, isNotEmpty);
        expect(p.rating, inInclusiveRange(3.0, 5.0), reason: p.id);
        expect(p.reviewCount, greaterThanOrEqualTo(0), reason: p.id);
        final box = _cityBox[p.city];
        if (box != null) {
          final (minLat, maxLat, minLng, maxLng) = box;
          expect(
            p.lat,
            inInclusiveRange(minLat, maxLat),
            reason: '${p.id} lat ${p.lat} ngoài box ${p.city}',
          );
          expect(
            p.lng,
            inInclusiveRange(minLng, maxLng),
            reason: '${p.id} lng ${p.lng} ngoài box ${p.city}',
          );
        }
      }
    });

    test('mọi food: rating hợp lệ + đủ nguyên liệu', () async {
      final foods = await _repo.getFoods();
      for (final f in foods) {
        expect(f.name, isNotEmpty);
        expect(f.image, isNotEmpty);
        expect(f.rating, inInclusiveRange(3.0, 5.0), reason: f.id);
        expect(f.ingredients, isNotEmpty, reason: f.id);
        expect(f.howToEat, isNotEmpty, reason: f.id);
      }
    });
  });

  group('ExploreScreen không tràn khi list dài hơn (Chunk 7)', () {
    setUpAll(_loadFonts);

    Future<void> pumpExplore(
      WidgetTester tester,
      Size size, {
      required List<Object> overflowErrors,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          exploreRepositoryProvider.overrideWithValue(_repo),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const ExploreScreen()),
          GoRoute(
            path: '/notifications',
            builder: (_, _) => const Scaffold(body: Text('notifications')),
          ),
          GoRoute(
            path: '/chat',
            builder: (_, _) => const Scaffold(body: Text('chat')),
          ),
          GoRoute(
            path: '/search',
            builder: (_, _) => const Scaffold(body: Text('search')),
          ),
          GoRoute(
            path: '/marketplace',
            builder: (_, _) => const Scaffold(body: Text('marketplace')),
          ),
          GoRoute(
            path: '/place/:id',
            builder: (_, _) => const Scaffold(body: Text('place')),
          ),
          GoRoute(
            path: '/food/:id',
            builder: (_, _) => const Scaffold(body: Text('food')),
          ),
        ],
      );

      final oldOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        final msg = details.exceptionAsString();
        if (msg.contains('overflow') || msg.contains('RenderFlex')) {
          overflowErrors.add(details.exception);
        }
        oldOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = oldOnError);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            locale: const Locale('vi'),
            supportedLocales: AppStrings.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: router,
          ),
        ),
      );
      // Mock repo delay 140-150ms + load lần 2 qua Future.wait.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Card đầu tiên dùng originalName ('Hồ Hoàn Kiếm'), không phải
      // name ('Hoan Kiem Lake') — kiểm tra ngay khi còn trong viewport.
      expect(find.text('Hồ Hoàn Kiếm'), findsOneWidget);
      // Cuộn hết list để mọi card đều được build/layout.
      // Dùng pump có giới hạn thay vì pumpAndSettle: màn có animation
      // chạy liên tục nên pumpAndSettle có thể không bao giờ settle.
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, -400),
        1000,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, -400),
        1000,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
    }

    testWidgets('360x800 không tràn', (tester) async {
      final errors = <Object>[];
      await pumpExplore(
        tester,
        const Size(360, 800),
        overflowErrors: errors,
      );
      expect(errors, isEmpty, reason: errors.join('\n'));
    });

    testWidgets('320x700 không tràn', (tester) async {
      final errors = <Object>[];
      await pumpExplore(
        tester,
        const Size(320, 700),
        overflowErrors: errors,
      );
      expect(errors, isEmpty, reason: errors.join('\n'));
    });
  });
}
