import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goroute_fe/core/deeplink/deep_link_parser.dart';
import 'package:goroute_fe/core/localization/app_strings.dart';
import 'package:goroute_fe/features/goong/data/goong_models.dart';
import 'package:goroute_fe/features/goong/data/goong_repository.dart';

void main() {
  group('parseDeepLinkToRoute — scheme ondetour://', () {
    test('trip / place / event về đúng route', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://trip/abc123')),
        '/trips/abc123',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://place/hoan-kiem')),
        '/place/hoan-kiem',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://event/ev9')),
        '/events/ev9',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://user/u7')),
        '/users/u7',
      );
    });

    test('dạng số nhiều cũng nhận', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://trips/abc')),
        '/trips/abc',
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://places/hoan-kiem')),
        '/place/hoan-kiem',
      );
    });

    test('quest chưa có route chi tiết nên về danh sách quest', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('ondetour://quest/q1')),
        '/quests',
      );
    });

    test('thiếu id / kind lạ / scheme lạ -> null', () {
      expect(parseDeepLinkToRoute(Uri.parse('ondetour://trip/')), isNull);
      expect(parseDeepLinkToRoute(Uri.parse('ondetour://unknown/x')), isNull);
      expect(parseDeepLinkToRoute(Uri.parse('myapp://trip/abc')), isNull);
      expect(parseDeepLinkToRoute(Uri.parse('https://example.com/trip/1')), isNull);
    });
  });

  group('parseDeepLinkToRoute — https onestudy.id.vn', () {
    test('/goroute/u/{id} theo đặc tả', () {
      expect(
        parseDeepLinkToRoute(
          Uri.parse('https://onestudy.id.vn/goroute/u/user42'),
        ),
        '/users/user42',
      );
    });

    test('dạng đối xứng /goroute/trip|place|event', () {
      expect(
        parseDeepLinkToRoute(
          Uri.parse('https://onestudy.id.vn/goroute/trip/t1'),
        ),
        '/trips/t1',
      );
      expect(
        parseDeepLinkToRoute(
          Uri.parse('https://onestudy.id.vn/goroute/place/p1'),
        ),
        '/place/p1',
      );
    });

    test('thiếu id hoặc sai host -> null', () {
      expect(
        parseDeepLinkToRoute(Uri.parse('https://onestudy.id.vn/goroute/u/')),
        isNull,
      );
      expect(
        parseDeepLinkToRoute(Uri.parse('https://onestudy.id.vn/other/u/1')),
        isNull,
      );
    });
  });

  group('extractDeepLinkRoute', () {
    test('tìm link trong đoạn text được share', () {
      expect(
        extractDeepLinkRoute(
          'Xem chuyến này nè https://onestudy.id.vn/goroute/u/u9 nhé!',
        ),
        '/users/u9',
      );
      expect(
        extractDeepLinkRoute('Mở ondetour://place/hoan-kiem đi'),
        '/place/hoan-kiem',
      );
    });

    test('text không chứa link OnDetour -> null', () {
      expect(extractDeepLinkRoute('Chào bạn, khỏe không?'), isNull);
      expect(
        extractDeepLinkRoute('Xem https://google.com/search?q=da+lat nhé'),
        isNull,
      );
    });
  });

  group('AppStrings — 12 locale + fallback', () {
    test('đủ 12 locale, mỗi locale có tên hiển thị', () {
      expect(AppStrings.supportedLocales.length, 12);
      for (final locale in AppStrings.supportedLocales) {
        expect(
          AppStrings.localeNames[locale.languageCode],
          isNotNull,
          reason: 'thiếu tên hiển thị cho ${locale.languageCode}',
        );
      }
    });

    test('dịch đúng ở vi/en/zh/ja', () {
      expect(AppStrings.translate(const Locale('vi'), 'navHome'), 'Trang chủ');
      expect(AppStrings.translate(const Locale('en'), 'navHome'), 'Home');
      expect(AppStrings.translate(const Locale('zh'), 'navHome'), '首页');
      expect(AppStrings.translate(const Locale('ja'), 'settings'), '設定');
      expect(AppStrings.translate(const Locale('th'), 'save'), 'บันทึก');
      expect(AppStrings.translate(const Locale('pt'), 'trips'), 'Viagens');
    });

    test('locale lạ fallback sang tiếng Anh', () {
      expect(AppStrings.translate(const Locale('xx'), 'navHome'), 'Home');
      expect(AppStrings.translate(const Locale('ru'), 'save'), 'Save');
    });

    test('key chưa từng có -> trả về chính key, không crash', () {
      expect(AppStrings.translate(const Locale('vi'), 'keyKhongTonTai'), 'keyKhongTonTai');
    });
  });

  group('Goong models — parse chịu field thiếu/null', () {
    test('GoongSuggestion đủ field', () {
      final s = GoongSuggestion.fromJson({
        'placeId': 'goong-sample-hoan-kiem',
        'name': 'Hồ Hoàn Kiếm',
        'address': 'Hoàn Kiếm, Hà Nội',
        'lat': 21.0278,
        'lng': 105.8342,
      });
      expect(s.placeId, 'goong-sample-hoan-kiem');
      expect(s.lat, 21.0278);
    });

    test('GoongSuggestion thiếu field -> giá trị mặc định, không crash', () {
      final s = GoongSuggestion.fromJson({'name': 'Chỗ nào đó'});
      expect(s.placeId, '');
      expect(s.address, '');
      expect(s.lat, isNull);
    });

    test('GoongGeocodeResult thiếu tọa độ -> mặc định Hà Nội', () {
      final g = GoongGeocodeResult.fromJson({});
      expect(g.lat, 21.0278);
      expect(g.lng, 105.8342);
      expect(g.note, isNull);
    });
  });

  group('MockGoongRepository', () {
    test('autocomplete lọc theo tên/địa chỉ, rỗng khi không khớp', () async {
      final repo = MockGoongRepository();
      // 'hoàn kiếm' khớp cả tên Hồ Hoàn Kiếm lẫn địa chỉ của Nhà Thờ Lớn
      // (cùng ở Hoàn Kiếm, Hà Nội) — lọc theo tên HOẶC địa chỉ.
      final hits = await repo.autocomplete('hoàn kiếm');
      expect(hits.length, 2);
      expect(hits.map((s) => s.placeId), contains('goong-sample-hoan-kiem'));

      final one = await repo.autocomplete('lăng chủ tịch');
      expect(one.length, 1);
      expect(one.first.placeId, 'goong-sample-lang-chu-tich');

      expect(await repo.autocomplete('không có chỗ này'), isEmpty);
      expect(await repo.autocomplete(''), isEmpty);
      expect(await repo.autocomplete('  '), isEmpty);
    });

    test('placeDetail trả đúng mẫu, sai id -> null', () async {
      final repo = MockGoongRepository();
      expect(
        (await repo.placeDetail('goong-sample-nha-tho-lon'))?.name,
        'Nhà Thờ Lớn Hà Nội',
      );
      expect(await repo.placeDetail('khong-co'), isNull);
    });
  });
}
